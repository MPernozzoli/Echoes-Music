import type { Dictionary } from "../types";

export const it: Dictionary = {
  lang: "it",
  ogLocale: "it_IT",
  languageName: "Italiano",

  common: {
    skipToContent: "Vai al contenuto",
    languageLabel: "Lingua",
    comingSoon: "In arrivo su App Store",
    download: "Scarica su App Store",
    comingSoonNote: "Echoes non è ancora su App Store. Arriva presto.",
    updated: "Ultimo aggiornamento",
    missing: "da completare: {field}",
    nav: { feel: "Com’è", privacy: "Privacy", pricing: "Prezzo", faq: "Domande" },
    footer: {
      tagline: "Scrivi che momento è. La canzone arriva.",
      legalHeading: "Note legali e assistenza",
      trademark:
        "Apple, Apple Music, Apple Intelligence, iPhone, iPad, Mac, Apple Vision Pro, iCloud e App Store sono marchi di Apple Inc. Echoes Music è un’app indipendente, non affiliata ad Apple né da essa sponsorizzata.",
    },
    pages: {
      home: "Echoes Music",
      support: "Assistenza",
      privacy: "Privacy",
      terms: "Termini d’uso",
      cookies: "Cookie",
      legal: "Note legali",
      acknowledgements: "Riconoscimenti",
    },
    notFound: {
      title: "Questa pagina non c’è",
      body: "L’indirizzo è cambiato o non è mai esistito.",
      back: "Torna alla pagina iniziale",
    },
  },

  home: {
    meta: {
      title: "Echoes Music: scrivi che momento è, trova la canzone giusta",
      description:
        "Scrivi una sensazione, un ricordo o aggiungi una foto: Echoes ti propone brani veri su Apple Music e aggiusta il tiro mentre gli parli. Per iPhone, iPad, Mac e Apple Vision Pro. In arrivo su App Store.",
    },
    hero: {
      name: "Echoes Music",
      lede: "È come avere un amico fissato con la musica: gli dici a cosa stai pensando e lui ti passa la canzone giusta.",
      phrase: { lead: "Camminare da solo", last: "in città, di notte" },
      reading: "Un passo regolare, con sintetizzatori più morbidi quando le strade si svuotano.",
      songsLabel: "Brani proposti nell’esempio",
      songs: [
        { title: "Midnight City", artist: "M83" },
        { title: "Nightcall", artist: "Kavinsky" },
        { title: "A Real Hero", artist: "College & Electric Youth" },
        { title: "Space Song", artist: "Beach House" },
        { title: "Intro", artist: "The xx" },
      ],
      note: "È un esempio. Le canzoni cambiano con le parole, e con chi le scrive.",
    },
    feel: {
      title: "Scrivi come parleresti a un amico",
      items: [
        {
          h: "Bastano le tue parole",
          p: "Una sensazione, un ricordo, una serata precisa. Non servono generi né nomi giusti: scrivi quello che diresti a chi ti conosce bene.",
        },
        {
          h: "Ogni conversazione è un momento",
          p: "Echoes ricorda cosa ti ha già proposto e non si ripete. Scrivi «più lento», «senza voce», «altri così» e lui aggiusta il tiro, senza perdere il filo.",
        },
        {
          h: "Anche da una foto",
          p: "Aggiungi un’immagine: Echoes guarda la scena, la luce e i colori, e parte da lì.",
        },
        {
          h: "Sorprendimi",
          p: "Per quando non sai cosa scrivere. Un tocco, e arriva qualcosa che non avevi chiesto.",
        },
        {
          h: "Impara i tuoi gusti",
          p: "Da quello che chiedi, da quando rispondi «È questo» o «Non è questo», dai brani che tieni e che ascolti. Se vuoi, anche dalla tua libreria di Apple Music e dalla cronologia di ascolto. Quello che ha imparato puoi leggerlo e cancellarlo quando vuoi.",
        },
        {
          h: "Canzoni vere, su Apple Music",
          p: "Ogni proposta è un brano del catalogo di Apple Music: lo ascolti subito, lo tieni da parte, lo aggiungi alla tua libreria.",
        },
      ],
    },
    examples: {
      title: "Cose che puoi scrivere",
      intro: "Qualche inizio, e il tipo di risposta che ti aspetta.",
      items: [
        {
          prompt: "Una sera d’estate che ricordo ancora, calda e un po’ amara",
          result: "Canzoni che tengono insieme il caldo e la malinconia. Per prima, quella che ci va più vicino.",
        },
        {
          prompt: "Qualcosa come Dreams dei Fleetwood Mac, ma più lento",
          result: "Parte da un brano che conosci e si sposta nella direzione che gli indichi.",
        },
        {
          prompt: "Pioggia sulla finestra, niente da fare",
          result: "Musica per restare dove sei, senza fretta.",
        },
        {
          prompt: "L’album Kind of Blue di Miles Davis",
          result: "Quando sai già cosa vuoi, lo trova e basta. E non consuma richieste.",
        },
      ],
    },
    screens: {
      title: "Com’è fatta",
      shots: [
        {
          file: "iphone-it-light-player",
          alt: "Il player di Echoes su iPhone: il brano Midnight City in ascolto, con i pulsanti «È questo» e «Non è questo» e, in alto, il momento da cui arriva.",
          caption: "Mentre ascolti, dici se è la canzone giusta. Echoes ne tiene conto.",
        },
        {
          file: "iphone-it-light-collection",
          dark: "iphone-it-dark-collection-playing",
          alt: "La Raccolta di Echoes su iPhone: nuovo momento, brani tenuti, ascoltati di recente, catalogo Apple Music e l’elenco dei momenti per data.",
          caption: "La Raccolta: i tuoi momenti, in ordine di tempo.",
        },
        {
          file: "iphone-it-light-kept",
          alt: "L’elenco dei brani tenuti su iPhone: sotto ogni canzone, il momento da cui è arrivata.",
          caption: "I brani che tieni, ognuno con il momento da cui è arrivato.",
        },
      ],
    },
    privacy: {
      title: "Le tue parole restano tue",
      items: [
        {
          h: "Sul tuo dispositivo",
          p: "Quello che scrivi viene interpretato da Apple Intelligence sul dispositivo. Anche le foto vengono lette lì, e non lo lasciano mai.",
        },
        {
          h: "Per trovare la musica",
          p: "Ad Apple Music arrivano nomi di artisti, titoli e parole chiave ricavati dalla richiesta. Quando c’è un testo da controllare, titoli, artisti e parole chiave vanno a LRCLIB, un archivio di testi libero e aperto. Se il tema di una canzone resta incerto, il tema e brevi riassunti dei brani possono passare da Apple Private Cloud Compute.",
        },
        {
          h: "Nel tuo iCloud privato",
          p: "Momenti, brani tenuti e gusti si sincronizzano fra i tuoi dispositivi. Non serve registrarsi: un account Echoes non esiste.",
        },
        {
          h: "Solo se lo scegli",
          p: "Conteggi di utilizzo per categoria e segnalazioni di errore. Partono soltanto se li attivi tu, e non contengono mai le tue parole, le foto, i brani o gli artisti.",
        },
      ],
      link: "Leggi l’informativa sulla privacy",
    },
    pricing: {
      title: "Dieci richieste al giorno, gratis. Un solo acquisto per non contarle più.",
      body: [
        "Echoes include 10 richieste al giorno interpretate da Apple Intelligence. Contano solo quelle che ti portano dei brani, e si rinnovano a mezzanotte. Cercare un titolo, un artista o un album preciso non le consuma.",
        "Con un acquisto una tantum le richieste diventano illimitate. Nessun abbonamento: vale su iPhone, iPad e Mac con lo stesso account Apple. Il prezzo lo trovi su App Store.",
      ],
    },
    requirements: {
      title: "Cosa serve",
      items: [
        "iPhone, iPad, Mac o Apple Vision Pro con iOS, iPadOS, macOS o visionOS 26.4 o successivi.",
        "Apple Intelligence attiva, per interpretare quello che scrivi. Senza, Echoes cerca per parole chiave e i risultati sono meno precisi.",
        "Un abbonamento ad Apple Music per ascoltare i brani interi. Senza, senti le anteprime di 30 secondi.",
        "iCloud, se vuoi ritrovare tutto sugli altri tuoi dispositivi.",
      ],
    },
    faq: {
      title: "Domande",
      items: [
        {
          q: "Quando esce?",
          a: "Echoes è in arrivo su App Store. Una data ancora non c’è: appena l’app è disponibile, in questa pagina compare il link per scaricarla.",
        },
        {
          q: "È gratis?",
          a: "Sì: scaricarla non costa nulla e ogni giorno hai 10 richieste. Se vuoi toglierti il limite, c’è un solo acquisto, una volta sola. Niente abbonamenti.",
        },
        {
          q: "Mi serve un abbonamento ad Apple Music?",
          a: "Per ascoltare i brani interi, sì. Senza abbonamento Echoes funziona lo stesso e ti fa sentire le anteprime di 30 secondi.",
        },
        {
          q: "Funziona con Spotify o altri servizi?",
          a: "No. Echoes lavora con Apple Music.",
        },
        {
          q: "Devo creare un account?",
          a: "No. Non c’è nessuna registrazione. Se usi iCloud, momenti e brani tenuti si sincronizzano nel tuo spazio privato; altrimenti restano sul dispositivo.",
        },
        {
          q: "Echoes ascolta la musica per scegliere?",
          a: "No. Lavora su quello che scrivi, sulle informazioni del catalogo (stile, genere, anno) e, quando serve, sui testi. L’audio non viene analizzato.",
        },
        {
          q: "Le proposte sono sempre giuste?",
          a: "No, e non potrebbero esserlo: le interpreta un modello di intelligenza artificiale, che a volte capisce male. Per questo puoi rispondere «Non è questo» o spiegarti meglio: Echoes riprova, tenendo conto di quello che hai detto.",
        },
        {
          q: "In che lingue è l’app?",
          a: "In italiano e in inglese.",
        },
        {
          q: "Dove finiscono i miei dati?",
          a: "Quasi tutto resta sul tuo dispositivo e nel tuo iCloud privato. Il dettaglio è nell’[informativa sulla privacy](~/privacy/).",
        },
      ],
    },
    closing: {
      phrase: "Che momento è?",
      body: "È la domanda che trovi sulla pagina bianca di Echoes. Il resto lo scrivi tu.",
    },
  },

  support: {
    meta: {
      title: "Assistenza – Echoes Music",
      description:
        "Come contattare l’assistenza di Echoes Music e le risposte ai problemi più comuni: Apple Intelligence, Apple Music, acquisti, iCloud e dati.",
    },
    title: "Assistenza",
    intro: [
      "Qualcosa non funziona, o non è chiaro? Qui sotto trovi le risposte ai casi più comuni. Se non basta, scrivici.",
    ],
    contactHeading: "Scrivici",
    contact: [
      "E-mail: {owner.supportEmail}",
      "Rispondiamo in italiano e in inglese. Per aiutarti prima, indica il dispositivo, la versione del sistema e che cosa stavi facendo. Non serve mandarci quello che hai scritto nell’app: noi non lo vediamo, e non ci serve.",
    ],
    topicsHeading: "Casi comuni",
    topics: [
      {
        q: "Echoes dice che cerca per parole chiave",
        a: [
          "Succede quando Apple Intelligence è disattivata, si sta ancora preparando oppure non è disponibile sul dispositivo. Attivala in Impostazioni › Apple Intelligence e Siri (su Mac: Impostazioni di Sistema › Apple Intelligence e Siri). Se l’hai appena attivata, il modello può impiegare un po’ a scaricarsi.",
        ],
      },
      {
        q: "Sento solo 30 secondi di ogni brano",
        a: [
          "Senza un abbonamento ad Apple Music attivo, Echoes riproduce le anteprime. Con l’abbonamento i brani si ascoltano interi. L’abbonamento si gestisce con Apple, non con Echoes.",
        ],
      },
      {
        q: "Echoes non trova brani o non accede ad Apple Music",
        a: [
          "Controlla di aver consentito l’accesso ad Apple Music: Impostazioni › App › Echoes Music. Senza quel permesso Echoes non può cercare nel catalogo né leggere la tua libreria.",
        ],
      },
      {
        q: "Ho comprato le richieste illimitate ma vedo ancora il limite",
        a: [
          "Apri le impostazioni di Echoes e tocca «Ripristina acquisti», usando lo stesso account Apple con cui hai comprato.",
        ],
      },
      {
        q: "Voglio un rimborso",
        a: [
          "Gli acquisti passano da Apple, che gestisce anche i rimborsi: richiedilo su [reportaproblem.apple.com](https://reportaproblem.apple.com). Noi non possiamo emetterli né vedere i tuoi dati di pagamento.",
        ],
      },
      {
        q: "I momenti non compaiono sugli altri dispositivi",
        a: [
          "La sincronizzazione usa il tuo iCloud. Verifica di aver effettuato l’accesso con lo stesso account Apple su tutti i dispositivi, che iCloud sia attivo per Echoes Music e che ci sia spazio disponibile. Se iCloud è spento, i momenti restano sul dispositivo su cui li hai scritti.",
        ],
      },
      {
        q: "Voglio cancellare i miei dati",
        a: [
          "Puoi fare tutto dall’app: elimini i singoli momenti dalla Raccolta e cancelli quello che Echoes ha imparato sui tuoi gusti da Impostazioni › Memoria. La cancellazione vale su tutti i tuoi dispositivi.",
          "Per togliere ogni dato anche da iCloud: Impostazioni › [il tuo nome] › iCloud › Gestisci spazio › Echoes Music. Disinstallando l’app elimini i dati sul dispositivo.",
          "Noi non conserviamo copie dei tuoi momenti, delle richieste o delle foto. I dettagli sono nell’[informativa sulla privacy](~/privacy/).",
        ],
      },
      {
        q: "Voglio smettere di condividere dati di utilizzo",
        a: [
          "In Echoes apri Impostazioni › Privacy e disattiva «Condividi dati di utilizzo e segnalazioni di errore». Gli invii si fermano subito e i conteggi sul dispositivo vengono cancellati.",
        ],
      },
    ],
  },

  legal: {
    privacy: {
      title: "Informativa sulla privacy",
      description:
        "Come Echoes Music tratta i dati: che cosa resta sul dispositivo e nel tuo iCloud, che cosa viene inviato per trovare la musica, che cosa parte solo con il tuo consenso.",
      intro: [
        "Questa informativa riguarda l’app Echoes Music e il sito echoesmusic.it. È scritta ai sensi degli articoli 13 e 14 del Regolamento (UE) 2016/679 («GDPR»).",
        "In breve: Echoes non ha account, non ha pubblicità e non ti traccia. Quello che scrivi viene interpretato sul tuo dispositivo; i tuoi momenti stanno sul dispositivo e nel tuo iCloud privato, dove noi non possiamo leggerli. A noi arrivano soltanto, e solo se lo attivi tu, conteggi di utilizzo per categoria e segnalazioni di errore.",
      ],
      sections: [
        {
          h: "1. Titolare del trattamento",
          body: [
            "Il titolare del trattamento è {owner.legalName}, {owner.address}, P.IVA {owner.vatNumber} (di seguito «noi»).",
            "Per qualsiasi richiesta sui tuoi dati scrivi a {owner.privacyEmail}. Non è stato nominato un responsabile della protezione dei dati (DPO), perché non ne ricorrono i presupposti.",
          ],
        },
        {
          h: "2. Dati che restano sul tuo dispositivo e nel tuo iCloud",
          body: [
            "Questi dati servono a far funzionare l’app e non ci vengono trasmessi: non li riceviamo, non possiamo leggerli e non ne teniamo copie.",
            [
              "**Quello che scrivi.** Le richieste vengono interpretate da Apple Intelligence, il modello linguistico di Apple, sul tuo dispositivo.",
              "**Le foto che aggiungi.** Vengono analizzate sul dispositivo per ricavarne pochi indizi sulla scena (per esempio «tramonto», «città», «luce calda»). Non vengono riconosciuti volti, testi, luoghi o identità, e la foto non lascia il dispositivo.",
              "**Momenti, brani tenuti, ascolti e risposte.** Le conversazioni («momenti»), i brani che tieni, quelli che ascolti in Echoes e le risposte «È questo» / «Non è questo».",
              "**Quello che Echoes impara sui tuoi gusti.** Un profilo di sole preferenze musicali, ricavato da ciò che chiedi, rispondi, tieni e ascolti. Puoi leggerlo e cancellarlo dalle impostazioni dell’app.",
              "**Libreria di Apple Music e cronologia di ascolto.** Se consenti l’accesso ad Apple Music, Echoes legge la tua libreria; se attivi l’opzione dedicata, anche la cronologia di ascolto. La lettura avviene sul dispositivo e viene ridotta ad artisti, generi, anni e numero di ascolti.",
              "**Il conteggio delle richieste del giorno**, per applicare il limite gratuito.",
            ],
            "Se sul dispositivo è attivo iCloud, questi dati vengono sincronizzati fra i tuoi dispositivi attraverso il database privato di iCloud (CloudKit) associato al tuo account Apple. Quello spazio è tuo: Apple lo gestisce secondo la propria informativa, e noi, come sviluppatori, non possiamo accedere al suo contenuto. Se iCloud è spento, tutto resta sul dispositivo.",
          ],
        },
        {
          h: "3. Dati inviati per trovare la musica",
          body: [
            "Per risponderti l’app deve consultare alcuni servizi. Le richieste partono direttamente dal tuo dispositivo e non passano da nostri server.",
            [
              "**Apple Music (Apple).** Nomi di artisti, titoli e parole chiave ricavati dalla tua richiesta, per cercare nel catalogo; inoltre le operazioni che chiedi tu, come riprodurre un brano o aggiungerlo alla libreria. Il rapporto con Apple Music è regolato dai termini e dall’informativa di Apple.",
              "**LRCLIB.** Quando serve controllare il testo di una canzone, l’app invia a LRCLIB (lrclib.net), un archivio di testi libero e aperto, titoli, nomi di artisti e parole chiave. La richiesta non contiene il tuo nome, un account o un identificativo; come ogni connessione a internet, rende visibile a LRCLIB il tuo indirizzo IP.",
              "**Apple Private Cloud Compute.** Quando il tema di una canzone resta incerto, il tema della richiesta, l’eventuale ambientazione e brevi riassunti dei brani possono essere elaborati da un modello di Apple attraverso Private Cloud Compute, l’infrastruttura con cui Apple esegue le richieste di Apple Intelligence e che, secondo quanto dichiara Apple, non le conserva e non le rende accessibili ad Apple stessa. Le tue foto non vengono mai inviate.",
            ],
          ],
        },
        {
          h: "4. Acquisti",
          body: [
            "L’acquisto delle richieste illimitate avviene tramite App Store. Il pagamento è gestito da Apple: noi non riceviamo il tuo nome, i tuoi dati di pagamento né il tuo indirizzo. L’app verifica sul dispositivo, tramite i sistemi di Apple, se l’acquisto è presente. Da Apple riceviamo soltanto rendiconti aggregati delle vendite.",
          ],
        },
        {
          h: "5. Dati che riceviamo solo con il tuo consenso",
          body: [
            "Nelle impostazioni dell’app, alla voce Privacy, c’è l’opzione «Condividi dati di utilizzo e segnalazioni di errore». È disattivata finché non la attivi tu. Se la attivi:",
            [
              "**Conteggi di utilizzo.** L’app invia a un nostro server eventi per categoria: l’avvio dell’app; che tipo di richiesta hai fatto e se conteneva una foto (sì/no); se è stata usata Apple Intelligence; l’esito (riuscita, vuota, errore); la fascia di tempo impiegato; la fascia del numero di brani trovati; riproduzioni, salti, brani tenuti o tolti ed errori di riproduzione; le risposte «È questo» / «Non è questo» con la fascia di posizione del brano; il sistema operativo. Non vengono mai inviati il testo delle richieste, le foto, i titoli, gli artisti, né identificativi tuoi o del dispositivo. Il server è ospitato presso Supabase, che agisce come nostro responsabile del trattamento. Come per ogni connessione, il server riceve l’indirizzo IP da cui parte l’invio: non lo associamo ai conteggi e non lo usiamo per identificarti.",
              "**Segnalazioni di errore.** Se l’app si chiude in modo anomalo, alla successiva apertura invia una segnalazione a Firebase Crashlytics (Google), nostro responsabile del trattamento. La segnalazione contiene informazioni tecniche: la traccia dell’errore, il modello del dispositivo, la versione del sistema e dell’app, e un identificativo casuale dell’installazione generato da Crashlytics. Non contiene le tue richieste, le foto o i brani.",
            ],
            "Puoi revocare il consenso in qualsiasi momento disattivando la stessa opzione: gli invii si fermano, i conteggi presenti sul dispositivo vengono cancellati e le segnalazioni di errore non ancora inviate vengono eliminate. La revoca non pregiudica la liceità del trattamento precedente.",
          ],
        },
        {
          h: "6. Il sito echoesmusic.it",
          body: [
            "Il sito non usa cookie, non usa strumenti di analisi o di tracciamento e non carica risorse da terze parti (anche i caratteri tipografici sono serviti dal sito stesso). I dettagli sono nell’[informativa sui cookie](~/cookies/).",
            "Come ogni sito, il fornitore che lo ospita ({owner.hostingProvider}) tratta per nostro conto i dati tecnici della connessione (indirizzo IP, data e ora, pagina richiesta, tipo di browser) nei registri del server, per il tempo necessario a garantire sicurezza e funzionamento.",
            "Se ci scrivi per assistenza, trattiamo il tuo indirizzo e-mail e il contenuto del messaggio per risponderti.",
          ],
        },
        {
          h: "7. Finalità e basi giuridiche",
          body: [
            [
              "**Fornire l’app e le sue funzioni** (ricerca dei brani, verifica dei testi, sincronizzazione, limite giornaliero, acquisto): esecuzione del contratto di cui sei parte, art. 6, par. 1, lett. b) GDPR. Per questi trattamenti, svolti sul dispositivo o direttamente verso i servizi indicati al punto 3, noi non riceviamo dati.",
              "**Migliorare l’app con conteggi di utilizzo e segnalazioni di errore**: il tuo consenso, art. 6, par. 1, lett. a) GDPR.",
              "**Rispondere alle richieste di assistenza**: esecuzione di misure richieste da te, art. 6, par. 1, lett. b) GDPR.",
              "**Sicurezza e funzionamento del sito**: nostro legittimo interesse, art. 6, par. 1, lett. f) GDPR.",
              "**Adempiere a obblighi di legge**, per esempio fiscali o in risposta a richieste dell’autorità: art. 6, par. 1, lett. c) GDPR.",
            ],
            "Non prendiamo decisioni basate unicamente su trattamenti automatizzati che producano effetti giuridici su di te, e non facciamo profilazione a fini pubblicitari. Il profilo dei tuoi gusti musicali serve solo a scegliere i brani, sta sul tuo dispositivo e nel tuo iCloud, e noi non lo vediamo.",
          ],
        },
        {
          h: "8. Chi riceve i dati",
          body: [
            [
              "**Apple** (Apple Distribution International Ltd., Irlanda, e Apple Inc., Stati Uniti), per Apple Music, iCloud, App Store, Apple Intelligence e Private Cloud Compute. Apple agisce come titolare autonomo, secondo la propria [informativa](https://www.apple.com/legal/privacy/).",
              "**LRCLIB** ([lrclib.net](https://lrclib.net)), servizio indipendente che riceve le ricerche di testi descritte al punto 3.",
              "**Supabase** (Supabase, Inc., Stati Uniti), responsabile del trattamento per il server che riceve i conteggi di utilizzo, ospitato nell’Unione europea, solo se hai dato il consenso.",
              "**Google** (Google Ireland Ltd. e Google LLC), responsabile del trattamento per Firebase Crashlytics, solo se hai dato il consenso.",
              "**Il fornitore di hosting del sito**, responsabile del trattamento per i registri del server.",
            ],
            "Non vendiamo dati e non li comunichiamo a terzi per finalità di marketing.",
          ],
        },
        {
          h: "9. Trasferimenti fuori dallo Spazio economico europeo",
          body: [
            "Supabase e Google possono trattare i dati anche negli Stati Uniti. In tal caso il trasferimento avviene sulla base della decisione di adeguatezza relativa al Data Privacy Framework UE–USA, per i soggetti che vi aderiscono, o delle clausole contrattuali tipo approvate dalla Commissione europea (artt. 45 e 46 GDPR).",
            "LRCLIB è un servizio indipendente i cui server possono trovarsi fuori dallo Spazio economico europeo: l’invio delle ricerche di testi è necessario per eseguire il servizio che ci chiedi (art. 49, par. 1, lett. b) GDPR).",
          ],
        },
        {
          h: "10. Per quanto tempo",
          body: [
            [
              "**Dati sul dispositivo e in iCloud:** finché non li cancelli tu, dall’app o dalle impostazioni di iCloud, o finché non disinstalli l’app.",
              "**Conteggi di utilizzo:** sono privi di identificativi e vengono conservati in forma aggregata per {owner.analyticsRetention}.",
              "**Segnalazioni di errore:** Firebase Crashlytics le conserva per 90 giorni.",
              "**Messaggi di assistenza:** per il tempo necessario a risponderti e, in seguito, per il periodo in cui possono servire a tutelare i nostri diritti.",
              "**Registri del sito:** per il periodo stabilito dal fornitore di hosting, di norma poche settimane.",
            ],
          ],
        },
        {
          h: "11. I tuoi diritti",
          body: [
            "Puoi chiederci in qualsiasi momento l’accesso ai tuoi dati, la rettifica, la cancellazione, la limitazione del trattamento, la portabilità, e puoi opporti ai trattamenti basati sul legittimo interesse (artt. 15–22 GDPR). Puoi revocare il consenso quando vuoi, come indicato al punto 5. Scrivi a {owner.privacyEmail}: rispondiamo entro un mese.",
            "Tieni presente che i conteggi di utilizzo non contengono identificativi e che i tuoi momenti non sono in nostro possesso: per questi dati potremmo non essere in grado di identificarti (art. 11 GDPR), e il modo più diretto per esercitare i tuoi diritti è usare i comandi dell’app e di iCloud descritti nella pagina [Assistenza](~/support/).",
            "Se ritieni che il trattamento violi la normativa, puoi proporre reclamo al Garante per la protezione dei dati personali ([www.garanteprivacy.it](https://www.garanteprivacy.it)) o all’autorità di controllo del Paese in cui vivi o lavori.",
          ],
        },
        {
          h: "12. Minori",
          body: [
            "Echoes non è rivolta a minori di 14 anni e non raccogliamo consapevolmente dati di minori. Se ritieni che un minore ci abbia inviato dati, scrivici e li cancelleremo.",
          ],
        },
        {
          h: "13. Sicurezza",
          body: [
            "Le comunicazioni dell’app e del sito avvengono su connessioni cifrate. La scelta di lasciare i tuoi contenuti sul dispositivo e nel tuo iCloud è, prima di tutto, una misura di sicurezza: quello che non riceviamo non può essere perso né usato da noi.",
          ],
        },
        {
          h: "14. Modifiche",
          body: [
            "Se l’app o il sito cambiano il modo in cui trattano i dati, aggiorniamo questa pagina e la data in alto. Per le modifiche rilevanti ti avvisiamo nell’app.",
          ],
        },
      ],
    },

    terms: {
      title: "Termini d’uso",
      description:
        "Le condizioni per usare Echoes Music: licenza, richieste gratuite e acquisto, rimborsi tramite Apple, suggerimenti generati dall’intelligenza artificiale, responsabilità e legge applicabile.",
      intro: [
        "Questi termini regolano l’uso dell’app Echoes Music («Echoes», «l’app») e del sito echoesmusic.it. Usando l’app li accetti. Se non sei d’accordo, non usarla.",
        "L’app è fornita da {owner.legalName}, {owner.address}, P.IVA {owner.vatNumber} («noi»).",
      ],
      sections: [
        {
          h: "1. Che cos’è Echoes",
          body: [
            "Echoes è un’app che, a partire da quello che scrivi o da una foto, ti propone brani presenti nel catalogo di Apple Music e ti permette di ascoltarli, tenerli da parte e ritrovarli. Le conversazioni si chiamano «momenti».",
          ],
        },
        {
          h: "2. Requisiti",
          body: [
            "Per usare Echoes servono un dispositivo Apple compatibile con iOS, iPadOS, macOS o visionOS 26.4 o successivi e l’accesso ad Apple Music. Per interpretare le richieste serve Apple Intelligence: se non è attiva o non è disponibile, l’app cerca per parole chiave, con risultati meno precisi. Per ascoltare i brani interi serve un abbonamento ad Apple Music, che è un servizio di Apple, separato da Echoes e non compreso nel suo prezzo.",
          ],
        },
        {
          h: "3. Licenza",
          body: [
            "Ti concediamo una licenza personale, non esclusiva, non trasferibile e revocabile per usare l’app sui dispositivi Apple che possiedi o controlli, nei limiti delle regole d’uso previste dai Termini dei servizi multimediali di Apple. L’app è concessa in licenza, non venduta.",
            "Non puoi copiare, modificare, decompilare o distribuire l’app, né cederla, noleggiarla o concederla in sublicenza, salvo quanto la legge ti consente in modo inderogabile.",
          ],
        },
        {
          h: "4. Richieste gratuite e acquisto",
          body: [
            "L’app include ogni giorno 10 richieste interpretate da Apple Intelligence. Contano solo le richieste che producono brani; il conteggio riparte a mezzanotte, ora locale. Le ricerche di un titolo, un artista o un album preciso e le ricerche per parole chiave non vengono contate.",
            "Con un acquisto in-app una tantum («Richieste illimitate») il limite giornaliero viene rimosso. Non è un abbonamento e non si rinnova. Il prezzo è quello indicato su App Store al momento dell’acquisto, comprensivo delle imposte applicabili.",
            "L’acquisto è legato al tuo account Apple e puoi ripristinarlo dalle impostazioni dell’app sugli altri tuoi dispositivi compatibili.",
            "Possiamo modificare in futuro il numero di richieste gratuite; chi ha già acquistato le richieste illimitate le conserva.",
          ],
        },
        {
          h: "5. Pagamento, recesso e rimborsi",
          body: [
            "Il pagamento è gestito da Apple tramite App Store, alle condizioni di Apple. Noi non riceviamo i tuoi dati di pagamento.",
            "Se sei un consumatore nell’Unione europea hai diritto di recedere entro 14 giorni dall’acquisto di un contenuto digitale, nei limiti previsti dalla legge e dai termini di Apple. Recesso e rimborsi si chiedono ad Apple, su [reportaproblem.apple.com](https://reportaproblem.apple.com): noi non possiamo emettere rimborsi direttamente.",
          ],
        },
        {
          h: "6. Uso consentito",
          body: [
            "Usa Echoes per il tuo ascolto personale. Non puoi:",
            [
              "usare l’app per scopi illeciti o per violare diritti di terzi;",
              "aggirare il limite giornaliero, i sistemi di protezione dell’app o quelli di Apple Music;",
              "estrarre in modo automatizzato dati dall’app o dai servizi a cui si collega;",
              "usare l’app per addestrare modelli di intelligenza artificiale o per costruire un servizio concorrente.",
            ],
          ],
        },
        {
          h: "7. Suggerimenti generati dall’intelligenza artificiale",
          body: [
            "Le proposte di Echoes, le frasi che le accompagnano e quello che l’app impara sui tuoi gusti sono generati da modelli di intelligenza artificiale. Possono essere imprecisi, incompleti o non adatti a ciò che intendevi, e possono includere brani con contenuti espliciti se il tuo account Apple Music li consente.",
            "Le indicazioni su atmosfera, energia e tema di una canzone sono stime basate su stile, informazioni di catalogo e, quando disponibili, testi: l’app non analizza l’audio. Non sono consigli professionali di alcun tipo, e Echoes non è uno strumento medico o terapeutico.",
          ],
        },
        {
          h: "8. Apple Music e altri servizi di terzi",
          body: [
            "Il catalogo, la riproduzione, la libreria e le anteprime sono forniti da Apple Music, un servizio di Apple soggetto ai suoi termini. La disponibilità dei brani dipende dal tuo Paese e dal tuo abbonamento e può cambiare senza preavviso.",
            "Per controllare i testi l’app consulta LRCLIB, un archivio indipendente. Non controlliamo questi servizi e non rispondiamo della loro disponibilità o dei loro contenuti.",
          ],
        },
        {
          h: "9. Proprietà intellettuale",
          body: [
            "L’app, il suo nome, la grafica e i testi sono nostri o dei nostri licenzianti. La musica, le copertine e i testi delle canzoni appartengono ai rispettivi titolari: Echoes non te ne trasferisce alcun diritto e non permette di scaricarli.",
            "Quello che scrivi resta tuo. Non lo riceviamo e non ne acquisiamo alcun diritto.",
            "I componenti di terzi usati nell’app e nel sito sono elencati nei [Riconoscimenti](~/acknowledgements/).",
          ],
        },
        {
          h: "10. Disponibilità e modifiche dell’app",
          body: [
            "Lavoriamo perché Echoes funzioni bene, ma non garantiamo che sia sempre disponibile o priva di errori. Possiamo aggiornare, modificare o ritirare funzioni, anche per adeguarci a cambiamenti dei sistemi Apple o dei servizi di terzi. Se una modifica riduce in modo rilevante ciò che hai acquistato, restano fermi i diritti che la legge ti riconosce.",
          ],
        },
        {
          h: "11. Garanzie e responsabilità",
          body: [
            "Se sei un consumatore, hai i diritti previsti dalla legge, compresa la garanzia legale di conformità per i contenuti e i servizi digitali (artt. 135-octies e seguenti del Codice del consumo). Nulla in questi termini li limita.",
            "Fermo quanto sopra, e nei limiti consentiti dalla legge, l’app è fornita «così com’è» e non rispondiamo dei danni indiretti o imprevedibili, né di quelli dovuti a servizi di terzi, a un uso non conforme a questi termini o a cause fuori dal nostro ragionevole controllo. Non escludiamo né limitiamo la responsabilità per dolo o colpa grave, né quella che la legge non permette di escludere.",
          ],
        },
        {
          h: "12. Durata e cessazione",
          body: [
            "La licenza vale finché usi l’app. Puoi smettere quando vuoi, disinstallandola. Se violi questi termini in modo grave, la licenza cessa e devi smettere di usare l’app.",
          ],
        },
        {
          h: "13. Clausole relative ad Apple",
          body: [
            "Questi termini sono un accordo fra te e noi, non con Apple. Per quanto riguarda l’uso dell’app su dispositivi Apple:",
            [
              "Apple non è responsabile dell’app né dei suoi contenuti, e non ha alcun obbligo di fornire manutenzione o assistenza per l’app.",
              "Se l’app non è conforme a una garanzia applicabile, puoi avvisare Apple, che ti rimborserà l’eventuale prezzo d’acquisto; nei limiti massimi consentiti dalla legge, Apple non ha altri obblighi di garanzia sull’app.",
              "Apple non è responsabile di reclami tuoi o di terzi relativi all’app o al suo possesso e uso, compresi quelli per responsabilità da prodotto, mancata conformità a requisiti di legge o violazione delle norme a tutela dei consumatori o della privacy.",
              "In caso di contestazioni di terzi secondo cui l’app viola loro diritti di proprietà intellettuale, ne rispondiamo noi, non Apple.",
              "Dichiari di non trovarti in un Paese soggetto a embargo del governo degli Stati Uniti o da esso designato come sostenitore del terrorismo, e di non figurare in elenchi governativi statunitensi di soggetti vietati o sottoposti a restrizioni.",
              "Apple e le sue controllate sono terzi beneficiari di questi termini: accettandoli, Apple acquisisce il diritto di farli valere nei tuoi confronti.",
            ],
          ],
        },
        {
          h: "14. Legge applicabile e foro",
          body: [
            "Questi termini sono regolati dalla legge italiana. Se sei un consumatore, restano ferme le tutele inderogabili della legge del Paese in cui risiedi, ed è competente il giudice del luogo in cui hai la residenza o il domicilio. Negli altri casi è competente in via esclusiva il Foro di Milano.",
          ],
        },
        {
          h: "15. Modifiche a questi termini",
          body: [
            "Possiamo aggiornare questi termini, per esempio quando l’app cambia. Pubblichiamo la nuova versione in questa pagina con la data di aggiornamento e, per le modifiche rilevanti, ti avvisiamo nell’app. Se continui a usare l’app dopo l’entrata in vigore, accetti la nuova versione.",
          ],
        },
        {
          h: "16. Contatti",
          body: [
            "Per domande su questi termini: {owner.supportEmail}. Per l’assistenza, vedi la pagina [Assistenza](~/support/).",
          ],
        },
      ],
    },

    cookies: {
      title: "Informativa sui cookie",
      description:
        "echoesmusic.it non usa cookie né strumenti di tracciamento. Ecco che cosa viene salvato nel browser e perché non c’è nessun banner.",
      intro: [
        "Questo sito non usa cookie. Per questo non trovi nessun banner da accettare.",
      ],
      sections: [
        {
          h: "Che cosa non facciamo",
          body: [
            [
              "Nessun cookie, né nostro né di terze parti.",
              "Nessuno strumento di analisi delle visite, nessun pixel pubblicitario, nessun tracciamento.",
              "Nessuna risorsa caricata da altri domini: pagine, immagini e caratteri tipografici arrivano tutti da echoesmusic.it.",
            ],
          ],
        },
        {
          h: "Che cosa viene salvato nel tuo browser",
          body: [
            "Una sola cosa, e solo se usi il selettore della lingua: la lingua che hai scelto, salvata nella memoria locale del browser (localStorage) con il nome «echoes.lang». Serve a riproporti quella lingua quando torni all’indirizzo principale del sito. Non contiene dati personali, non viene inviata a nessun server e resta finché non cancelli i dati del sito dal browser.",
            "È una memorizzazione tecnica, necessaria a fornire una funzione che hai chiesto tu: per questo non richiede consenso (art. 122 del Codice privacy e Linee guida del Garante del 10 giugno 2021).",
          ],
        },
        {
          h: "Registri del server",
          body: [
            "Come ogni sito, il server che ospita queste pagine registra i dati tecnici delle richieste (indirizzo IP, data e ora, pagina, tipo di browser). Ne parliamo nell’[informativa sulla privacy](~/privacy/).",
          ],
        },
        {
          h: "L’app",
          body: [
            "L’app Echoes Music non è un sito e non usa cookie. Che cosa tratta, e dove, è spiegato nell’[informativa sulla privacy](~/privacy/).",
          ],
        },
        {
          h: "Se qualcosa cambia",
          body: [
            "Se un giorno il sito dovesse usare cookie o strumenti che richiedono il tuo consenso, aggiorneremo questa pagina e te lo chiederemo prima.",
          ],
        },
      ],
    },

    legal: {
      title: "Note legali",
      description: "Chi pubblica Echoes Music e il sito echoesmusic.it: dati del titolare, contatti, marchi e diritti.",
      intro: ["Le informazioni su chi pubblica l’app Echoes Music e questo sito."],
      sections: [
        {
          h: "Chi siamo",
          body: [
            "{owner.legalName}",
            "{owner.address}",
            "Partita IVA: {owner.vatNumber}",
            "E-mail: {owner.supportEmail}",
            "{owner.pec?PEC: }",
          ],
        },
        {
          h: "Diritti sui contenuti",
          body: [
            "I testi, la grafica e le immagini di questo sito e dell’app sono nostri o dei nostri licenzianti e non possono essere riprodotti senza autorizzazione, salvo gli usi consentiti dalla legge.",
            "I titoli delle canzoni e i nomi degli artisti citati nel sito compaiono solo come esempi e appartengono ai rispettivi titolari. Le schermate mostrano l’app con dati dimostrativi.",
          ],
        },
        {
          h: "Marchi",
          body: [
            "Apple, Apple Music, Apple Intelligence, iPhone, iPad, Mac, Apple Vision Pro, iCloud e App Store sono marchi di Apple Inc., registrati negli Stati Uniti e in altri Paesi. Echoes Music è un’app indipendente: non è affiliata ad Apple, né da essa approvata o sponsorizzata.",
          ],
        },
        {
          h: "Responsabilità per i collegamenti",
          body: [
            "Il sito contiene collegamenti a siti di terzi (per esempio Apple e LRCLIB). Non ne controlliamo i contenuti e non ne rispondiamo.",
          ],
        },
        {
          h: "Altri documenti",
          body: [
            "[Informativa sulla privacy](~/privacy/), [Termini d’uso](~/terms/), [Informativa sui cookie](~/cookies/), [Riconoscimenti](~/acknowledgements/), [Assistenza](~/support/).",
          ],
        },
      ],
    },

    acknowledgements: {
      title: "Riconoscimenti",
      description: "I componenti e i servizi di terzi usati dall’app Echoes Music e da questo sito, con le rispettive licenze.",
      intro: ["Echoes esiste anche grazie al lavoro di altri. Qui c’è l’elenco, con le licenze."],
      sections: [
        {
          h: "Bricolage Grotesque",
          body: [
            "Il carattere delle tue parole, nell’app e in questo sito. Copyright 2022 The Bricolage Grotesque Project Authors, usato secondo la SIL Open Font License 1.1.",
            "[Testo della licenza](/fonts/OFL.txt) · [Progetto](https://github.com/ateliertriay/bricolage)",
          ],
        },
        {
          h: "LRCLIB",
          body: [
            "I testi vengono controllati su LRCLIB, un archivio di testi libero e aperto. [lrclib.net](https://lrclib.net)",
          ],
        },
        {
          h: "Apple",
          body: [
            "L’app usa MusicKit per il catalogo e la riproduzione di Apple Music, i modelli di Apple Intelligence per interpretare le richieste, Vision per leggere le foto sul dispositivo, CloudKit per la sincronizzazione e StoreKit per l’acquisto.",
          ],
        },
        {
          h: "Firebase Crashlytics",
          body: [
            "Per le segnalazioni di errore, solo se le attivi. SDK di Google, distribuito con licenza Apache 2.0. [firebase.google.com](https://firebase.google.com/docs/crashlytics)",
          ],
        },
        {
          h: "Questo sito",
          body: [
            "Costruito con [Vite](https://vite.dev) e [React](https://react.dev) (licenza MIT) e pubblicato come pagine statiche, senza script di terze parti.",
          ],
        },
      ],
    },
  },
};
