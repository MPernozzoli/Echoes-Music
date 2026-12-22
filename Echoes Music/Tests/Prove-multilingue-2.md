# Ricerca multilingue di Echoes · seconda prova

Il motore ha restituito almeno una proposta in **10 richieste su 12**, contro 3 nella prima prova. Le combinazioni distinte con un risultato sono 8 su 10. Restano senza risposta la solitudine in giapponese e la guerra in italiano.

## Risultati

Ogni riga corrisponde a una richiesta del [test iniziale](Prove-multilingue.md). La colonna “Prima” indica quanti brani erano passati allora. I conteggi intermedi si riferiscono alla nuova prova. La prima proposta è quella che la ricerca di un singolo brano mostrerebbe prima di eventuali filtri dell’app.

| N. | Richiesta | Prima | Righe Apple | Candidati | Testi | Lingua | Sintesi | Ora | Prima proposta |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | Un brano in giapponese sul primo amore | 0 | 53 | 8 | 4 | 4 | 4 | 1 | [Hikaru Utada - 初恋](https://music.apple.com/it/song/1538152429) |
| 2 | Una canzone in giapponese sulla solitudine | 0 | 60 | 8 | 3 | 2 | 2 | 0 | — |
| 3 | Un brano in tedesco sulla nostalgia di casa | 0 | 38 | 8 | 8 | 6 | 6 | 1 | [OK KID - Heimweh](https://music.apple.com/it/song/1674710956) |
| 4 | Una canzone in inglese sul lutto | 0 | 60 | 8 | 8 | 8 | 8 | 1 | [Colossus - Bereavement](https://music.apple.com/it/song/644629379) |
| 5 | Una canzone in portoghese sulla nostalgia | 0 | 60 | 8 | 3 | 1 | 1 | 1 | [Jussara Silveira, Toni Costa & Fernando Nunes - Saudade Da Saudade](https://music.apple.com/it/song/574898647) |
| 6 | Un brano in coreano sulla speranza | 1 | 60 | 8 | 5 | 4 | 4 | 2 | [박세아 - 희망](https://music.apple.com/it/song/1014423659) |
| 7 | Una canzone in italiano sulla guerra | Blocco | 48 | 8 | 7 | 6 | 4 | 0 | — |
| 8 | A song in Japanese about first love | 0 | 53 | 8 | 4 | 4 | 4 | 1 | [Hikaru Utada - 初恋](https://music.apple.com/it/song/1538152429) |
| 9 | Un brano in giapponese sull’amicizia | 1 | 55 | 8 | 4 | 3 | 3 | 2 | [Berryz工房 - 友情 純情 Oh 青春](https://music.apple.com/it/song/216804348) |
| 10 | Una canzone in inglese sul primo amore | 0 | 59 | 8 | 7 | 6 | 6 | 3 | [Raging Fyah - First Love](https://music.apple.com/it/song/1553887625) |
| 11 | A song in German about homesickness | 0 | 36 | 8 | 7 | 7 | 7 | 1 | [Johannes Falk - Heimweh](https://music.apple.com/it/song/1300575640) |
| 12 | Una canzone in arabo sull’amore | 1 | 60 | 8 | 4 | 4 | 4 | 1 | [Ramy Ayach - Qesset Hob (Oriental Version)](https://music.apple.com/it/song/1454404943) |

## Metodo

Le 12 richieste coprono 10 combinazioni di tema e lingua. I casi 1 e 8, come 3 e 11, differiscono per la lingua della richiesta. La lingua di risposta è rimasta l’italiano. Il test usa Apple Intelligence su Mac, il catalogo pubblico Apple con mercato italiano e LRCLIB. La prova non include le playlist MusicKit, la cronologia o il profilo personale. Durante la sessione ho riutilizzato le risposte Apple per ricerche identiche. Le righe di catalogo possono contenere duplicati.

Ho contato fino a otto candidati per richiesta, gli abbinamenti con un testo, i testi che superano il controllo linguistico, le sintesi prodotte dal modello e i brani selezionati prima del limite di visualizzazione. La lingua viene rilevata sul testo disponibile, senza ascoltare l’audio. Le sintesi dei testi lunghi si basano sul primo e sull’ultimo segmento. Un risultato vuoto non esclude altri brani pertinenti nel catalogo.

Per ripetere le richieste in sequenza dalla cartella principale del progetto si può eseguire il comando seguente.

```sh
bash "Echoes Music/Tests/run.sh" --multilingual
```

Lo script registra le ricerche e le proposte in una cartella temporanea. Restituisce come codice di uscita il numero di richieste senza risultati o interrotte. Per questa rilevazione ho aggiunto contatori a una copia temporanea del test. Non ho salvato i testi dei brani nel progetto.

## Ricerche e proposte aggiuntive

1. 初めての恋 · 初恋 · 友達 · 恋人 · eill 初恋
2. 孤独 · 寂しさ · 友達 · 仲間 · 一人になること
3. Heimnostalgie · Heimweh · Freunde · Häuser · OK KID Heimweh
4. mourning · bereavement · friends · memories · Tantric Mourning
5. nostalgia · saudade · amigos · bandeirinhas · Jussara Silveira Saudade da Saudade
6. 희망 · 기대 · 친구들 · 꿈들 · 박세아 희망
    - [SEVENTEEN - Lean On Me](https://music.apple.com/it/song/1182849882)
7. guerra · conflitto · soldati · arma · Higashi Guerra
8. 初めての恋 · 初恋 · 友達 · 恋人 · eill 初恋
9. 友情 · 親しみ · 友達 · 仲間 · Berryz工房 友情 純情 oh 青春
    - [GOOD COMING - 仲間](https://music.apple.com/it/song/1229340350)
10. first love · initial love · crushes · bffs · Raging Fyah First Love
    - [Jennifer Lopez - First Love](https://music.apple.com/it/song/1442871782)
    - [Adele - First Love](https://music.apple.com/it/song/295832777)
11. Heimweh · Kummersucht · Freunde · Familie · OK KID Heimweh
12. حب · عشق · أصدقاء · شخصيات · Majid Al Mohandis يا حب يا حب

## Verifica dei primi risultati

Ho confrontato le prime proposte con i testi disponibili e con le sintesi prodotte senza mostrare al modello il titolo o il tema richiesto. È una valutazione qualitativa. Le soglie sono state affinate durante le prove sullo stesso campione, quindi questi numeri non stimano la precisione su richieste nuove.

- **1 e 8, primo amore in giapponese.** [初恋 di Hikaru Utada](https://www.sonymusic.co.jp/Music/Info/utadahikaru/hatsukoi/track3.html) descrive la scoperta di un sentimento nuovo. La sintesi del modello usa una parafrasi che la prima versione scartava.
- **2, solitudine in giapponese.** Le ricerche più dirette non hanno prodotto testi utilizzabili fra i candidati verificati. L’espansione verso amici e compagni ha trovato canzoni sul legame tra persone. Il filtro le ha scartate.
- **3, nostalgia di casa in tedesco.** [Heimweh degli OK KID](https://lyricsweb.com/song/ok-kid/ok-kid-heimweh) esprime la tensione fra il desiderio di casa e la difficoltà di tornare.
- **4, lutto in inglese.** [Bereavement dei Colossus](https://jesusfreakhideout.com/lyrics/new/track.asp?track_id=19846) parla di perdita, senso di colpa e memoria. Il filtro ha escluso un candidato meno preciso, [Mourning di Post Malone](https://www.revolt.tv/article/2023-05-19/303455/post-malone-mourning-single), incentrato sul consumo di alcol.
- **5, nostalgia in portoghese.** [Saudade da Saudade](https://www.ouvirmusica.com.br/jussara-silveira/discografia/jussara-silveira-1997-1997/1546759/) richiama l’assenza di una persona e il ricordo del rapporto. Il testo è stato abbinato al primo interprete, con ulteriori musicisti accreditati da Apple.
- **6, speranza in coreano.** [희망 di 박세아](https://music.bugs.co.kr/track/4432686?wl_ref=list_tr_08) racconta il coraggio di superare le difficoltà insieme e guardare al futuro. La seconda proposta, già presente nel primo test, è più vicina al sostegno reciproco.
- **7, guerra in italiano.** Due valutazioni hanno restituito un errore del modello. La ricerca è proseguita, ma nessun brano ha superato il filtro. [Soldati di Luca Barbarossa](https://lyricstranslate.com/it/luca-barbarossa-soldati-lyrics) è un possibile falso negativo. La sintesi ha colto la paura dei soldati e il ricordo di una persona cara, senza riconoscere abbastanza chiaramente il nesso con la guerra.
- **9, amicizia in giapponese.** [友情 純情 Oh 青春 delle Berryz工房](https://www.uta-net.com/song/54876/) parla di come gli amici si incoraggiano. Anche [仲間 dei GOOD COMING](https://www.uta-net.com/song/125351/) supera il filtro.
- **10, primo amore in inglese.** [First Love dei Raging Fyah](https://www.lyricdown.com/lrc/raging-fyah-first-love-5312108) descrive il desiderio di ritrovare il primo amore. Le alternative interpretano il tema in modo meno diretto.
- **11, nostalgia di casa in tedesco, richiesta in inglese.** [Heimweh di Johannes Falk](https://www.lyricdown.com/lyrics/johannes-falk-heimweh-1768041) lega il sentirsi smarriti alla mancanza di casa. Cambiando la lingua della richiesta cambia l’interprete, pur restando pertinente il tema.
- **12, amore in arabo.** [Qesset Hob di Ramy Ayach](https://www.youtube.com/watch?v=IW_SChxR914) racconta l’innamoramento e il desiderio di vicinanza.
