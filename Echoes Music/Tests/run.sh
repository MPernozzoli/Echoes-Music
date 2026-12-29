#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d /tmp/echoes-matching.XXXXXX)
echo "Results in $work"
if [[ "${1:-}" == "--scenes" ]]; then
    shift
    if [[ $# == 0 ]]; then echo "Supply paths to sample images." >&2; exit 1; fi
    swiftc -parse-as-library -default-isolation MainActor \
        "../Echoes Music/"{EchoesModels,ChatMemory,UserMemory,NativeDiscoveryEngine,CloudReview,LyricResearch,ListeningRequest,MusicLibraryInsight,PhotoScene}.swift \
        SceneCheck.swift -o "$work/SceneCheck"
    "$work/SceneCheck" "$@"
    exit 0
fi
compile() {
    swiftc -parse-as-library -default-isolation MainActor \
        "../Echoes Music/EchoesModels.swift" "../Echoes Music/ChatMemory.swift" "../Echoes Music/UserMemory.swift" "../Echoes Music/NativeDiscoveryEngine.swift" "../Echoes Music/CloudReview.swift" "../Echoes Music/LyricResearch.swift" "../Echoes Music/ListeningRequest.swift" "../Echoes Music/MusicLibraryInsight.swift" \
        StandInCatalog.swift "$1.swift" -o "$work/$1"
}
if [[ "${1:-}" == "--multilingual" ]]; then
    compile LiveLyrics
    n=0
    failed=0
    while IFS= read -r prompt; do
        n=$((n+1))
        echo "[$n] $prompt"
        if "$work/LiveLyrics" "$prompt" >"$work/$n.log" 2>&1; then
            echo "Results returned"
        else
            failed=$((failed+1))
        fi
        cat "$work/$n.log"
    done < multilingual.txt
    echo "$((n-failed))/$n returned results. Check relevance separately."
    exit "$failed"
fi
if [[ "${1:-}" == "--live-lyrics" ]]; then
    shift
    compile LiveLyrics
    "$work/LiveLyrics" "$@"
    exit 0
fi
if [[ "${1:-}" == "--chat" ]]; then
    # Live multi-turn chat: ./run.sh --chat "first request" "follow-up" …  or  ./run.sh --chat --surprise 3
    shift
    compile MultiTurn
    "$work/MultiTurn" "$@"
    exit $?
fi
if [[ "${1:-}" == "--counts" ]]; then
    # Songs per result on a prompt file: ./run.sh --counts [file] [row numbers…]
    shift
    compile Counts
    file="${1:-prompts.tsv}"
    if [[ $# -gt 0 ]]; then shift; fi
    "$work/Counts" "$file" "$@" | tee "$work/counts.jsonl"
    exit 0
fi
if [[ "${1:-}" == "--classify" ]]; then
    # What kind of request each phrase is, as the engine understands it by itself:
    # ./run.sh --classify [rules|warm]   ("rules": the regular expressions alone; "warm": reader loaded first, as in the app)
    swiftc -parse-as-library -default-isolation MainActor \
        "../Echoes Music/"{EchoesModels,ChatMemory,UserMemory,NativeDiscoveryEngine,CloudReview,LyricResearch,ListeningRequest,MusicLibraryInsight}.swift \
        ClassifyChecks.swift -o "$work/ClassifyChecks"
    "$work/ClassifyChecks" classification.tsv "${2:-}" | tee "$work/classification.txt"
    exit 0
fi
if [[ "${1:-}" == "--meaning" ]]; then
    compile LyricMeaning
    "$work/LyricMeaning"
    exit 0
fi
compile CloudReviewCheck
"$work/CloudReviewCheck"
compile Checks
"$work/Checks" prompts.tsv
compile MemoryChecks
"$work/MemoryChecks"
swiftc -parse-as-library -default-isolation MainActor \
    "../Echoes Music/"{EchoesModels,ChatMemory,UserMemory,NativeDiscoveryEngine,CloudReview,LyricResearch,ListeningRequest,MusicLibraryInsight,ImprovementMetrics}.swift \
    MetricsCheck.swift -o "$work/MetricsCheck"
"$work/MetricsCheck"
engine=("../Echoes Music/"{EchoesModels,ChatMemory,UserMemory,NativeDiscoveryEngine,CloudReview,LyricResearch,ListeningRequest,MusicLibraryInsight,SyncMerge}.swift)
swiftc -parse-as-library -default-isolation MainActor "${engine[@]}" \
    "../Echoes Music/"{MomentRules,RequestAllowance,SyncMonitor}.swift MomentChecks.swift -o "$work/MomentChecks"
"$work/MomentChecks"
swiftc -parse-as-library -default-isolation MainActor "${engine[@]}" TasteChecks.swift -o "$work/TasteChecks"
"$work/TasteChecks"
swiftc -parse-as-library -default-isolation MainActor "${engine[@]}" NoveltyChecks.swift -o "$work/NoveltyChecks"
"$work/NoveltyChecks"
swiftc -parse-as-library -default-isolation MainActor "${engine[@]}" \
    "../Echoes Music/ListeningSignals.swift" ListeningChecks.swift -o "$work/ListeningChecks"
"$work/ListeningChecks"
swiftc -parse-as-library -default-isolation MainActor "${engine[@]}" \
    "../Echoes Music/"{EchoesStorage,NativePersistence}.swift PersistenceChecks.swift -o "$work/PersistenceChecks"
"$work/PersistenceChecks"
swiftc -parse-as-library "../Echoes Music/"{WaitingLines,WaitingAtmosphere}.swift WaitingChecks.swift -o "$work/WaitingChecks"
"$work/WaitingChecks"
if [[ "${1:-}" == "--checks" ]]; then exit 0; fi
compile Evaluate
dataset=prompts.tsv
if [[ "${2:-}" == "en" ]]; then dataset=english.tsv; fi
"$work/Evaluate" "$dataset" | tee "$work/results.jsonl"
node -e '
const rows = require("node:fs").readFileSync(process.argv[1],"utf8").trim().split("\n").map(line => JSON.parse(line))
const valid = rows.filter(r => r.queries?.length && r.reply?.trim())
const count = require("node:fs").readFileSync(process.argv[2],"utf8").trim().split("\n").length
console.log("Valid",valid.length,"/",count)
for (const key of ["energyOK","termOK","languageOK"]) {
    const graded = valid.filter(r => typeof r[key] === "boolean")
    console.log(key, graded.filter(r => r[key]).length, "/", graded.length)
}
const times = valid.map(r => r.seconds).sort((a,b) => a-b)
console.log("p50", times[Math.ceil(times.length * 0.5)-1], "p95", times[Math.ceil(times.length * 0.95)-1])
if (valid.length !== count) process.exitCode = 1
' "$work/results.jsonl" "$dataset"
if [[ "${1:-}" == "--catalog" ]]; then
    node CatalogSample.mjs "$work/results.jsonl" | tee "$work/catalog.jsonl"
    compile Selection
    "$work/Selection" "$dataset" "$work/results.jsonl" "$work/catalog.jsonl" | tee "$work/selection.txt"
fi
