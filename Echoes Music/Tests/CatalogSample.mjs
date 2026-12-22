// Optional, for synthetic test prompts only. This never runs in the app.
import { readFileSync } from 'node:fs'
import { setTimeout as delay } from 'node:timers/promises'

const cases = readFileSync(process.argv[2], 'utf8').trim().split('\n').map(line => JSON.parse(line))
for (const test of cases.slice(0, 5)) {
  for (const [index, term] of (test.queries ?? []).entries()) {
    const url = new URL('https://itunes.apple.com/search')
    url.search = new URLSearchParams({term, country: test.market ?? 'IT', media: 'music', entity: 'song', limit: '12'})
    try {
      const response = await fetch(url, {signal: AbortSignal.timeout(12000)})
      if (!response.ok) throw Error(response.statusText)
      const {results} = await response.json()
      const tracks = results.map(row => ({
        id: String(row.trackId), title: row.trackName, artist: row.artistName,
        album: row.collectionName ?? '', year: Number(row.releaseDate?.slice(0,4)) || null,
        genres: [row.primaryGenreName].filter(Boolean)
      }))
      console.log(JSON.stringify({id: test.id, index, term, tracks}))
    } catch (error) {
      console.error(term, error.message)
      process.exitCode = 1
    }
    await delay(3200)
  }
}
