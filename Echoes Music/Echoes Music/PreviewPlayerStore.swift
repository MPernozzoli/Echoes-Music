//
//  PreviewPlayerStore.swift
//  Echoes Music
//

import AVFoundation
import Combine
import Foundation
import MusicKit

enum PlaybackEngine: String {
    case idle
    case preview
    case appleMusic
}

struct PlaybackQueueContext: Hashable {
    let prompt: String
    let conversationID: String
    let searchID: String
}

struct PlaybackQueueItem: Identifiable, Hashable {
    let id: String
    let song: Song
    let context: PlaybackQueueContext?

    init(song: Song, context: PlaybackQueueContext?) {
        self.id = "\(song.id)::\(context?.searchID ?? "standalone")"
        self.song = song
        self.context = context
    }
}

@MainActor
final class PreviewPlayerStore: ObservableObject {
    @Published private(set) var currentSongID: String?
    @Published private(set) var currentSong: Song?
    @Published private(set) var queue: [PlaybackQueueItem] = []
    @Published private(set) var currentIndex = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var engine: PlaybackEngine = .idle

    @Published private(set) var appleAuthorizationStatus = MusicAuthorization.currentStatus
    @Published private(set) var appleCanPlayCatalog = false
    @Published private(set) var appleHasCloudLibrary = false
    @Published private(set) var isAppleMusicLoading = false

    @Published private(set) var isSyncingFavorites = false
    @Published var lastError: String?

    /// What the current play has shown: started, settled, listened, skipped. See `ListeningMeter`.
    var onListening: ((PlaybackQueueItem, ListeningEvent) -> Void)?

    private let applePlayer = ApplicationMusicPlayer.shared

    private var previewPlayer: AVPlayer?
    private var previewTimeObserver: Any?
    private var previewDurationObservation: NSKeyValueObservation?
    private var previewRateObservation: NSKeyValueObservation?
    private var previewEndObserver: NSObjectProtocol?

    private var appleStateCancellable: AnyCancellable?
    private var appleQueueCancellable: AnyCancellable?
    private var appleClockTask: Task<Void, Never>?
    private var appleCatalogCache: [String: MusicKit.Song] = [:]
    private var previousApplePlaybackStatus: MusicKit.MusicPlayer.PlaybackStatus = .stopped
    private var isTransitioningBetweenTracks = false
    /// The newest load. An older one that is still waiting must not touch the player.
    private var loadToken = 0
    /// The play being followed, with the item it belongs to.
    private var currentPlay: (item: PlaybackQueueItem, meter: ListeningMeter)?

    private var favoritesSyncTask: Task<Void, Never>?

#if !os(macOS)
    /// The playlist Echoes itself created. Only that one is ever edited: a playlist of the person's
    /// own that happens to be called "Echoes" is never touched.
    private let applePlaylistKey = "echoes.apple.created-playlist-id"
    private var sessionObservers: [NSObjectProtocol] = []
    /// A call or another app's sound stopped a preview that was playing: it goes on when the system says so.
    private var resumesPreviewAfterInterruption = false
#endif

    init() {
        bindApplePlayer()
#if !os(macOS)
        observeAudioSession()
#endif
        Task {
            await refreshAppleMusicStatus()
        }
    }

    var currentItem: PlaybackQueueItem? {
        guard queue.indices.contains(currentIndex) else { return nil }
        return queue[currentIndex]
    }

    var hasActivePlayer: Bool {
        currentSong != nil
    }

    var canGoNext: Bool {
        currentIndex < queue.count - 1
    }

    var canGoPrevious: Bool {
        currentIndex > 0 || currentTime > 3
    }

    var appleIsAuthorized: Bool {
        appleAuthorizationStatus == .authorized
    }

    func authorizeAppleMusic() async {
        isAppleMusicLoading = true
        let status = await MusicAuthorization.request()
        appleAuthorizationStatus = status
        await refreshAppleMusicStatus()
        isAppleMusicLoading = false
    }

    func refreshAppleMusicStatus() async {
        isAppleMusicLoading = true
        defer { isAppleMusicLoading = false }

        appleAuthorizationStatus = MusicAuthorization.currentStatus
        guard appleAuthorizationStatus == .authorized else {
            appleCanPlayCatalog = false
            appleHasCloudLibrary = false
            return
        }

        do {
            let subscription = try await MusicSubscription.current
            appleCanPlayCatalog = subscription.canPlayCatalogContent
            appleHasCloudLibrary = subscription.hasCloudLibraryEnabled
        } catch {
            // A status check is not something the person asked for: no alert. Without a
            // readable subscription the app plays previews and says so in the player.
            appleCanPlayCatalog = false
            appleHasCloudLibrary = false
        }
    }

    /// Whether the song can be heard here: in full with an Apple Music subscription, or as a preview.
    func canPlay(_ song: Song) -> Bool {
#if DEBUG
        if sampleMode { return song.catalogURL != "unavailable" }
#endif
        return shouldUseAppleMusic(for: song) || song.previewURLValue != nil
    }

#if DEBUG
    /// Sample data (`--ui-results`): the player shows a song without loading audio.
    private(set) var sampleMode = false

    func loadSample(_ songs: [Song], playing song: Song, context: PlaybackQueueContext?, at time: TimeInterval) {
        sampleMode = true
        queue = songs.map { PlaybackQueueItem(song: $0, context: context) }
        currentIndex = songs.firstIndex { $0.id == song.id } ?? 0
        currentSong = song
        currentSongID = song.id
        engine = .preview
        duration = 30
        currentTime = time
        isPlaying = true
    }

    func useSampleMode() { sampleMode = true }
#endif

    func toggle(song: Song, queue songs: [Song]? = nil, context: PlaybackQueueContext? = nil) {
        if currentSongID == song.id {
            Task { await toggleCurrentPlayback() }
            return
        }

        play(songs: songs ?? [song], startingAt: song, context: context)
    }

    func play(songs: [Song], startingAt startingSong: Song, context: PlaybackQueueContext? = nil) {
        let builtQueue = songs.map { PlaybackQueueItem(song: $0, context: context) }
        guard let index = builtQueue.firstIndex(where: { $0.song.id == startingSong.id }) else { return }
#if DEBUG
        if sampleMode {
            loadSample(songs, playing: startingSong, context: context, at: 0)
            return
        }
#endif

        // A replay or another edition of the same recording is not a skip.
        let same = currentSong.map { $0.id == startingSong.id || Song.workKey(artist: $0.artist, title: $0.title)
            == Song.workKey(artist: startingSong.artist, title: startingSong.title) } ?? false
        closePlay(same ? .replaced : .left)
        queue = builtQueue
        currentIndex = index

        Task {
            await loadCurrentItem(autoplay: true)
        }
    }

    func toggleCurrentPlayback() async {
        guard currentItem != nil else { return }
#if DEBUG
        if sampleMode {
            isPlaying.toggle()
            return
        }
#endif

        // The queue reached its end: play the last track again from the start.
        if currentPlay == nil, !isPlaying, !isTransitioningBetweenTracks, duration > 0, currentTime >= duration - 0.5 {
            await loadCurrentItem(autoplay: true)
            return
        }

        switch engine {
        case .preview:
            if isPlaying {
                measurePlay()
                currentPlay?.meter.pausedByPerson(now: Date())
                previewPlayer?.pause()
            } else {
                currentPlay?.meter.resumed(now: Date())
                activatePreviewSession()
                previewPlayer?.play()
                if !isTransitioningBetweenTracks { beginPlayIfNeeded() }
            }
        case .appleMusic:
            do {
                if isPlaying {
                    measurePlay()
                    currentPlay?.meter.pausedByPerson(now: Date())
                    applePlayer.pause()
                } else {
                    currentPlay?.meter.resumed(now: Date())
                    try await applePlayer.play()
                    if !isTransitioningBetweenTracks { beginPlayIfNeeded() }
                }
            } catch {
                lastError = String(localized: "Apple Music couldn’t play this song right now.")
            }
        case .idle:
            await loadCurrentItem(autoplay: true)
        }
    }

    func next() async {
        guard canGoNext else { return }
#if DEBUG
        if sampleMode {
            loadSample(queue.map(\.song), playing: queue[currentIndex + 1].song, context: queue[currentIndex + 1].context, at: 0)
            return
        }
#endif
        closePlay(.left)
        currentIndex += 1
        await loadCurrentItem(autoplay: true)
    }

    func previous() async {
        if currentTime > 3 {
            seek(to: 0)
            return
        }

        guard currentIndex > 0 else {
            seek(to: 0)
            return
        }

        closePlay(.left)
        currentIndex -= 1
        await loadCurrentItem(autoplay: true)
    }

    func seek(to time: TimeInterval) {
        measurePlay()
        currentPlay?.meter.seek(to: time, now: Date())
        switch engine {
        case .preview:
            previewPlayer?.seek(to: CMTime(seconds: time, preferredTimescale: 600))
        case .appleMusic:
            applePlayer.playbackTime = time
        case .idle:
            break
        }
        currentTime = time
    }

    func isPlaying(song: Song) -> Bool {
        currentSongID == song.id && isPlaying
    }

    func saveToAppleLibrary(song: Song) async {
#if os(macOS)
        lastError = String(localized: "Adding to the Apple Music library works on iPhone and iPad.")
#else
        guard appleIsAuthorized else {
            lastError = String(localized: "Allow access to Apple Music first.")
            return
        }
        guard appleCanPlayCatalog else {
            lastError = String(localized: "This Apple Music account can’t change its library.")
            return
        }
        guard let appleMusicID = song.appleMusicID else {
            lastError = String(localized: "This song has no Apple Music identifier.")
            return
        }

        do {
            let catalogSong = try await catalogSong(for: appleMusicID)
            try await MusicLibrary.shared.add(catalogSong)
        } catch {
            lastError = String(localized: "This song couldn’t be added to your Apple Music library.")
        }
#endif
    }

    func scheduleFavoritesSync(favorites: [Song], enabled: Bool) {
        favoritesSyncTask?.cancel()

#if DEBUG
        // Sample songs are not in the catalogue: nothing to copy to a playlist.
        if SampleScene.isActive { return }
#endif
        guard enabled else { return }
        guard appleIsAuthorized else { return }

        favoritesSyncTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 650_000_000)
            guard !Task.isCancelled else { return }
            await self?.syncFavoritesToProviders(favorites: favorites)
        }
    }

    private func syncFavoritesToProviders(favorites: [Song]) async {
        isSyncingFavorites = true
        defer { isSyncingFavorites = false }

        do {
#if !os(macOS)
            if appleIsAuthorized, appleCanPlayCatalog {
                try await syncAppleEchoesPlaylist(favorites: favorites)
            }
#endif
        } catch {
            // The copy runs by itself after a song is kept: stopped on purpose or offline, it says nothing
            // and is made again at the next change.
            if Task.isCancelled || error is CancellationError || (error as NSError).domain == NSURLErrorDomain { return }
            lastError = String(localized: "Echoes couldn’t update the “Echoes” playlist on Apple Music.")
        }
    }

    private func loadCurrentItem(autoplay: Bool) async {
        guard let item = currentItem else {
            clearPlaybackSession()
            return
        }

        closePlay(.replaced)
        loadToken += 1
        let token = loadToken
        isTransitioningBetweenTracks = true
        defer { if token == loadToken { isTransitioningBetweenTracks = false } }

        currentSongID = item.song.id
        currentSong = item.song
        currentTime = 0
        duration = 0

        clearPreviewPlayer()
        applePlayer.stop()

        // The permission can be granted by a search, after this store last looked: on a first
        // launch a subscriber would otherwise hear previews until the app is opened again.
        if appleAuthorizationStatus != MusicAuthorization.currentStatus {
            await refreshAppleMusicStatus()
            guard token == loadToken else { return }
        }

        if shouldUseAppleMusic(for: item.song) {
            let started = await startAppleMusicPlayback(for: item, autoplay: autoplay, token: token)
            guard token == loadToken, !started else { return }
        }

        if let url = item.song.previewURLValue {
            startPreviewPlayback(for: item, url: url, autoplay: autoplay)
            return
        }

        engine = .idle
        isPlaying = false
        lastError = String(localized: "This song can’t be played here. Open it in Apple Music.")
    }

    private func shouldUseAppleMusic(for song: Song) -> Bool {
        appleIsAuthorized && appleCanPlayCatalog && song.appleMusicID?.isEmpty == false
    }

    private func startPreviewPlayback(for item: PlaybackQueueItem, url: URL, autoplay: Bool) {
        engine = .preview

        let playerItem = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: playerItem)
        previewPlayer = player

        previewRateObservation = player.observe(\.rate, options: [.initial, .new]) { [weak self] observedPlayer, _ in
            Task { @MainActor [weak self] in
                guard let self, self.previewPlayer === observedPlayer else { return }
                let playing = observedPlayer.rate != 0
                if playing, !self.isPlaying { self.currentPlay?.meter.resumed(now: Date()) }
                self.isPlaying = playing
            }
        }

        previewDurationObservation = playerItem.observe(\.duration, options: [.initial, .new]) { [weak self] observedItem, _ in
            let seconds = observedItem.duration.seconds
            guard seconds.isFinite, !seconds.isNaN else { return }
            Task { @MainActor [weak self] in
                guard let self, self.previewPlayer?.currentItem === observedItem else { return }
                self.duration = seconds
                self.currentPlay?.meter.duration = seconds
            }
        }

        previewTimeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.4, preferredTimescale: 600),
            queue: .main
        ) { [weak self, weak player] time in
            Task { @MainActor [weak self, weak player] in
                guard let self, let player, self.previewPlayer === player else { return }
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
                self.measurePlay()
            }
        }

        let token = loadToken
        previewEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { [weak self] _ in
            Task { await self?.handleTrackCompletion(token: token) }
        }

        if autoplay {
            activatePreviewSession()
            player.play()
            beginPlayIfNeeded()
        }
    }

    /// A preview is the app's own sound: it plays with the silent switch on and with the screen locked,
    /// as a song does. Apple Music's player looks after its own playback, so this is only called for previews.
    private func activatePreviewSession() {
#if !os(macOS)
        let session = AVAudioSession.sharedInstance()
        do {
            if session.category != .playback { try session.setCategory(.playback, mode: .default) }
            try session.setActive(true)
        } catch {
            // The preview still plays with whatever session the system gives.
        }
#endif
    }

#if !os(macOS)
    private func observeAudioSession() {
        let center = NotificationCenter.default
        sessionObservers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let options = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt).map(AVAudioSession.InterruptionOptions.init) ?? []
            MainActor.assumeIsolated { self?.previewInterrupted(type, shouldResume: options.contains(.shouldResume)) }
        })
        sessionObservers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            MainActor.assumeIsolated { self?.previewRouteChanged(reason) }
        })
    }

    /// A call, an alarm, another app: the preview stops with it and goes on only if the system says it may.
    private func previewInterrupted(_ type: AVAudioSession.InterruptionType?, shouldResume: Bool) {
        guard engine == .preview, let player = previewPlayer else { return }
        switch type {
        case .began:
            resumesPreviewAfterInterruption = isPlaying || player.rate != 0
            measurePlay()
            player.pause()
        case .ended:
            let resumes = resumesPreviewAfterInterruption && shouldResume
            resumesPreviewAfterInterruption = false
            guard resumes else { return }
            currentPlay?.meter.resumed(now: Date())
            activatePreviewSession()
            player.play()
        default:
            break
        }
    }

    /// Headphones unplugged or a speaker gone: the preview does not go on out loud.
    private func previewRouteChanged(_ reason: AVAudioSession.RouteChangeReason?) {
        guard reason == .oldDeviceUnavailable, engine == .preview, let player = previewPlayer, player.rate != 0 else { return }
        measurePlay()
        player.pause()
    }
#endif

    private func startAppleMusicPlayback(for item: PlaybackQueueItem, autoplay: Bool, token: Int) async -> Bool {
        guard let appleMusicID = item.song.appleMusicID else { return false }

        do {
            let catalogSong = try await catalogSong(for: appleMusicID)
            guard token == loadToken else { return false }
            let queue = ApplicationMusicPlayer.Queue(for: [catalogSong], startingAt: catalogSong)
            if #available(iOS 26.4, macOS 26.4, *) {
                queue.affectsListeningHistory = true
            }

            applePlayer.queue = queue
            duration = catalogSong.duration ?? 0
            engine = .appleMusic

            if autoplay {
                try await applePlayer.play()
            } else {
                try await applePlayer.prepareToPlay()
            }
            guard token == loadToken else {
                // The person moved on while this was starting.
                if engine == .preview { applePlayer.stop() }
                return false
            }
            if autoplay { beginPlayIfNeeded() }

            syncApplePlaybackState()
            return true
        } catch {
            // No alert here: the preview plays instead, and a song with no preview says so itself.
            if token == loadToken { engine = .idle }
            return false
        }
    }

    /// The track finished, or the system stopped it. Never a skip.
    private func handleTrackCompletion(token: Int) async {
        guard token == loadToken else { return }
        closePlay(.ended)
        if canGoNext {
            currentIndex += 1
            await loadCurrentItem(autoplay: true)
            return
        }

        isPlaying = false
        currentTime = duration
    }

    private func bindApplePlayer() {
        appleStateCancellable = applePlayer.state.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in
                self?.syncApplePlaybackState()
            }

        appleQueueCancellable = applePlayer.queue.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in
                self?.syncApplePlaybackState()
            }

        appleClockTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 350_000_000)
                await MainActor.run {
                    guard let self, self.engine == .appleMusic else { return }
                    self.currentTime = max(0, self.applePlayer.playbackTime)
                    if self.applePlayer.state.playbackStatus == .playing { self.measurePlay() }
                }
            }
        }
    }

    private func syncApplePlaybackState() {
        guard engine == .appleMusic else { return }

        let status = applePlayer.state.playbackStatus
        isPlaying = status == .playing || status == .seekingForward || status == .seekingBackward

        if currentSong == nil, let entry = applePlayer.queue.currentEntry, let item = entry.item {
            switch item {
            case .song(let song):
                currentSongID = song.id.rawValue
                duration = song.duration ?? duration
            case .musicVideo:
                break
            @unknown default:
                break
            }
        }

        if previousApplePlaybackStatus == .playing, status == .stopped, !isTransitioningBetweenTracks {
            let token = loadToken
            Task { await handleTrackCompletion(token: token) }
        }

        if status == .playing, !isTransitioningBetweenTracks {
            // Resumed, also from the lock screen or after a call.
            if previousApplePlaybackStatus != .playing { currentPlay?.meter.resumed(now: Date()) }
            beginPlayIfNeeded()
        }

        previousApplePlaybackStatus = status
    }

    // MARK: Listening

    private var playerPosition: TimeInterval {
        switch engine {
        case .preview: previewPlayer?.currentTime().seconds ?? 0
        case .appleMusic: applePlayer.playbackTime
        case .idle: 0
        }
    }

    private func beginPlayIfNeeded() {
        guard currentPlay == nil, engine != .idle, let item = currentItem else { return }
        currentPlay = (item, ListeningMeter(source: engine == .preview ? .preview : .full, duration: duration > 0 ? duration : nil,
                                             position: max(0, playerPosition), now: Date()))
    }

    /// Reads the player and reports what the play has reached.
    private func measurePlay() {
        guard isPlaying, let item = currentPlay?.item, let events = currentPlay?.meter.advance(to: playerPosition, now: Date()) else { return }
        for event in events { onListening?(item, event) }
    }

    private func closePlay(_ ending: ListeningMeter.Ending) {
        guard currentPlay != nil else { return }
        // A stopped player no longer knows where it was.
        if ending == .left { measurePlay() }
        guard let item = currentPlay?.item, let events = currentPlay?.meter.finish(ending, now: Date()) else { return }
        currentPlay = nil
        for event in events { onListening?(item, event) }
    }

    private func clearPlaybackSession() {
        clearPreviewPlayer()
        applePlayer.stop()
        currentSongID = nil
        currentSong = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        engine = .idle
    }

    private func clearPreviewPlayer() {
        if let previewTimeObserver, let previewPlayer {
            previewPlayer.removeTimeObserver(previewTimeObserver)
            self.previewTimeObserver = nil
        }
        if let previewEndObserver {
            NotificationCenter.default.removeObserver(previewEndObserver)
            self.previewEndObserver = nil
        }
        previewDurationObservation = nil
        previewRateObservation = nil
        previewPlayer?.pause()
        previewPlayer = nil
    }

    private func catalogSong(for appleMusicID: String) async throws -> MusicKit.Song {
        if let cached = appleCatalogCache[appleMusicID] {
            return cached
        }

        var request = MusicCatalogResourceRequest<MusicKit.Song>(
            matching: \.id,
            equalTo: MusicItemID(rawValue: appleMusicID)
        )
        request.limit = 1
        let response = try await request.response()
        guard let song = response.items.first else {
            throw NativeDiscoveryError.noCatalogResults
        }
        appleCatalogCache[appleMusicID] = song
        return song
    }

#if !os(macOS)
    private func syncAppleEchoesPlaylist(favorites: [Song]) async throws {
        // Each song once, in the order they were kept.
        var seen = Set<String>()
        let songIDs = favorites.compactMap { $0.appleMusicID }.filter { !$0.isEmpty && seen.insert($0).inserted }
        let songs = try await fetchAppleCatalogSongs(ids: songIDs)
        let playlist = try await ensureAppleEchoesPlaylist()
        _ = try await MusicLibrary.shared.edit(
            playlist,
            items: songs
        )
    }

    private func ensureAppleEchoesPlaylist() async throws -> MusicKit.Playlist {
        if let cachedID = EchoesStorage.defaults.string(forKey: applePlaylistKey), !cachedID.isEmpty {
            if let playlist = try await fetchAppleLibraryPlaylist(id: cachedID) {
                return playlist
            }
            EchoesStorage.remove(applePlaylistKey)
        }

        // Never adopted by name: a playlist called "Echoes" that the app did not create is the person's own.
        let created = try await MusicLibrary.shared.createPlaylist(
            name: "Echoes",
            description: String(localized: "The songs you kept in Echoes.")
        )
        EchoesStorage.defaults.set(created.id.rawValue, forKey: applePlaylistKey)
        return created
    }

    private func fetchAppleLibraryPlaylist(id: String) async throws -> MusicKit.Playlist? {
        var request = MusicLibraryRequest<MusicKit.Playlist>()
        request.filter(matching: \.id, equalTo: MusicItemID(rawValue: id))
        let response = try await request.response()
        return response.items.first
    }

    private func fetchAppleCatalogSongs(ids: [String]) async throws -> [MusicKit.Song] {
        guard !ids.isEmpty else { return [] }
        let unresolvedIDs = ids.filter { appleCatalogCache[$0] == nil }

        if !unresolvedIDs.isEmpty {
            var request = MusicCatalogResourceRequest<MusicKit.Song>(
                matching: \.id,
                memberOf: unresolvedIDs.map { MusicItemID(rawValue: $0) }
            )
            request.limit = unresolvedIDs.count
            let response = try await request.response()
            for song in response.items {
                appleCatalogCache[song.id.rawValue] = song
            }
        }

        return ids.compactMap { appleCatalogCache[$0] }
    }
#endif
}
