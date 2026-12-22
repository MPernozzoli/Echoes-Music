# Prove multilingue di Echoes

La prova usa Apple Intelligence sul Mac, lo storefront italiano della ricerca pubblica Apple e i testi di LRCLIB. La lingua di risposta è impostata su italiano anche per i due messaggi in inglese. Le playlist MusicKit, la cronologia e il profilo personale non intervengono nella prova.

Le righe del catalogo possono includere versioni ripetute. Il motore valuta al massimo otto candidati per richiesta. La colonna “Testi” conta quelli abbinati per artista e titolo. “Lingua” conta quanti superano il riconoscimento automatico della lingua del testo fornito da LRCLIB. “Selezionati” precede il limite di visualizzazione. Questi numeri misurano il comportamento del motore, senza certificare la pertinenza dei risultati.

| N. | Richiesta | Righe Apple | Candidati | Testi | Lingua | Sintesi | Selezionati |
|---|---|---:|---:|---:|---:|---:|---:|
| 1 | Un brano in giapponese sul primo amore | 49 | 8 | 6 | 5 | 5 | 0 |
| 2 | Una canzone in giapponese sulla solitudine | 60 | 8 | 4 | 3 | 3 | 0 |
| 3 | Un brano in tedesco sulla nostalgia di casa | 47 | 8 | 5 | 2 | 2 | 0 |
| 4 | Una canzone in inglese sul lutto | 51 | 8 | 6 | 6 | 6 | 0 |
| 5 | Una canzone in portoghese sulla nostalgia | 60 | 8 | 5 | 3 | 3 | 0 |
| 6 | Un brano in coreano sulla speranza | 57 | 8 | 7 | 3 | 3 | 1 |
| 7 | Una canzone in italiano sulla guerra | 51 | — | — | — | — | Blocco del modello |
| 8 | A song in Japanese about first love | 49 | 8 | 6 | 5 | 5 | 0 |
| 9 | Un brano in giapponese sull’amicizia | 60 | 8 | 3 | 2 | 2 | 1 |
| 10 | Una canzone in inglese sul primo amore | 60 | 8 | 8 | 4 | 4 | 0 |
| 11 | A song in German about homesickness | 47 | 8 | 7 | 4 | 4 | 0 |
| 12 | Una canzone in arabo sull’amore | 48 | 8 | 3 | 3 | 3 | 1 |

## Ricerche inviate ad Apple e brani selezionati

1. 初恋 · 恋人たち · 思い出 · 笑顔 · KOHAKU 恋人たち
2. 孤独 · 友達 · 仲間 · 仲間たち · NMB48 友達
3. haus · Leute · Dinge · Familie · BLUTHUND x Ferris Leute
4. dolor per la perdita · friends · memories · dreams · Bonafide (Maz and Ziggy) feat. Bilal Saeed Memories;memories
5. nostalgia · amigos · bandeirinhas · fotos antigas · Roberto Carlos Amigos, Amigos (Amigos, Amigos)
6. 기대 · 친구들 · 팬들 · 멤버들 · Kim Dong Ryul 내 오랜 친구들
   - [SEVENTEEN - Lean On Me](https://music.apple.com/it/song/1182849882)
7. guerra · soldati · arma · bandiera · Massimo Pericolo Soldati
8. 初恋 · 恋人たち · 思い出 · 笑顔 · KOHAKU 恋人たち
9. 友情 · 友達 · 仲間 · 相棒 · NMB48 友達
   - [GOOD COMING - 仲間](https://music.apple.com/it/song/1229340350)
10. amor · bangers · buddies · crew · The Alchemist Bangers
11. haus · Leute · Dinge · Familie · BLUTHUND x Ferris Leute
12. حب · أصدقاء · شخصيات · أحلام · عز الدين الشويخ أحلام
   - [Ramy Ayach - Qesset Hob (Oriental Version)](https://music.apple.com/it/song/1454404943)

## Ripetere una prova

Dalla cartella del progetto, sostituire il testo fra virgolette con una delle richieste della tabella. Usare richieste di prova prive di dati personali. I risultati possono variare con il catalogo, il modello locale e la disponibilità dei testi.

```sh
bash "Echoes Music/Tests/run.sh" --live-lyrics "Un brano in giapponese sul primo amore"
```

Per questa rilevazione una copia temporanea del test ha contato anche i passaggi intermedi. Il comando standard mostra le ricerche, il totale delle righe Apple e la selezione finale.

## Valutazione

Su 12 richieste, 3 hanno restituito un brano, 8 nessuno e una si è interrotta per la segnalazione di contenuti sensibili del modello. Le due coppie di richieste equivalenti in italiano e inglese riguardano il primo amore in giapponese e la nostalgia di casa in tedesco. Il campione comprende quindi 10 combinazioni distinte di lingua e tema, con una sola esecuzione per formulazione.

- **Corrispondenze convincenti.** Il testo di [仲間 dei GOOD COMING](https://www.uta-net.com/song/125351/) racconta l’amicizia nel tempo. [Qesset Hob di Ramy Ayach](https://www.youtube.com/watch?v=IW_SChxR914) parla di innamoramento.
- **Corrispondenza parziale.** [Lean On Me dei SEVENTEEN](https://lyricsweb.com/song/seventeen/seventeen-lean-on-me) riguarda soprattutto il sostegno reciproco. La speranza si può inferire.
- **Falso negativo.** [初恋 di Hikaru Utada](https://www.sonymusic.co.jp/Music/Info/utadahikaru/hatsukoi/track3.html) era fra gli otto candidati e il testo ha superato il controllo del giapponese. La sintesi del modello usava “new love experience”, mentre il confronto richiedeva “first love”, “initial affection” o “first affection”.
- **Perdita del tema.** In entrambe le prove in tedesco il modello ha ridotto la nostalgia di casa alla casa. Per il lutto ha cercato concetti generici come ricordi e sogni. Per la solitudine in giapponese ha ampliato la ricerca verso amici e compagni.
- **Limite della prova.** L’assenza di risultati riguarda i candidati verificati. Non esclude altri brani pertinenti nel catalogo.
