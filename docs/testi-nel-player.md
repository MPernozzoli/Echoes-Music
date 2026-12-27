# Testi delle canzoni nel player

**Decisione di Massimo, 27 dicembre 2026: per ora non si mette niente nel player**, né i testi né il pulsante verso Apple Music.
Questo documento serve a riprendere il discorso senza rifare la ricerca. Non è un parere legale.

## Com'è oggi

- I testi arrivano da LRCLIB (`lrclib.net/api/search`), in `Echoes Music/Echoes Music/LyricResearch.swift`.
- Servono solo a verificare la lingua cantata e l'argomento di un brano. **Non vengono mai mostrati**, e deve restare così finché non c'è una licenza.
- `docs/app-store-connect.md` («Content rights») dichiara la stessa cosa: se cambia l'uso, va aggiornato anche quello.

## Perché non si possono mostrare i testi di LRCLIB

- **Nessun diritto dichiarato.** È un archivio gratuito a cui chiunque può contribuire. La licenza MIT copre il software del server, non i testi.
  Nella documentazione e nel repository non risultano accordi con gli editori né un permesso di visualizzazione.
  Il sito è leggibile solo in parte senza browser: eventuali condizioni pubblicate altrove non sono state viste.
- **I testi appartengono ad autori ed editori.** Per mostrarli per intero serve una licenza, anche se la fonte è gratuita.
- **App Store, regole 5.2.1 e 5.2.2.** Serve il permesso per il materiale protetto e per i contenuti di servizi terzi, e Apple può chiederne prova.
  LRCLIB offre un documento di autorizzazione per la revisione: da quanto si legge riguarda l'uso dell'API, non i diritti sui testi.

Anche l'uso attuale, dietro le quinte, è meno esposto ma non è coperto da una licenza esplicita.

## Strade possibili

| Strada | Cosa dà | Cosa serve |
|---|---|---|
| Pulsante «Leggi il testo su Apple Music» | Apre il brano su Apple Music, dove il testo c'è se disponibile | Nessuna licenza sui testi. MusicKit (`hasLyrics`) dice solo se il testo esiste, non lo fornisce |
| Musixmatch o LyricFind | Testi dentro il player | Contratto commerciale e preventivo |

Su Musixmatch, da fonti **non ufficiali** e da confermare: il piano gratuito dà circa il 30% del testo, l'uso commerciale si tratta con le vendite,
e ci sono obblighi di copyright visibile e di tracciamento delle visualizzazioni. Il tracciamento toccherebbe anche la privacy.
Nessun prezzo ufficiale trovato. Le condizioni di LyricFind non sono state verificate.

## Se si riprende

1. Il pulsante è il primo passo più semplice.
2. Per i testi nel player: preventivi, poi contratto controllato da un legale (Paesi coperti, testi sincronizzati, conservazione, uso per l'analisi).
3. Aggiornare `docs/app-store-connect.md`, `Settings/PrivacyPage.swift` e la privacy sul sito.

## Fonti (consultate il 27 dicembre 2026)

- [Documentazione LRCLIB](https://lrclib.net/docs) e [licenza del server](https://github.com/tranxuanthang/lrclib/blob/main/LICENSE)
- [Regole di revisione App Store](https://developer.apple.com/app-store/review/guidelines/)
- [`hasLyrics` in MusicKit](https://developer.apple.com/documentation/musickit/song/haslyrics.md) e [richiesta di accesso ai testi sul forum Apple](https://developer.apple.com/forums/thread/859013)
- [Scheda Musixmatch, non ufficiale](https://freeapihub.com/apis/musixmatch)
