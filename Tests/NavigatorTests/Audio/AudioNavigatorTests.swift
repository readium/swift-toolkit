//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import AVFoundation
import Foundation
@testable import ReadiumNavigator
@_spi(ExperimentalSelectors) import ReadiumShared
import Testing
import TestSupport

enum AudioNavigatorTests {
    @Suite("Reaching the end of the publication") @MainActor struct EndOfPublication {
        private let audiobook = Audiobook()

        @Test("seeking up to the end of the last resource ends the playback")
        func seekToEndOfLastResource() async {
            // Given the last resource.
            await audiobook.goToResource(at: lastTrackIndex)

            // When seeking up to its end.
            await audiobook.navigator.seek(to: trackDuration)

            // Then the playback is ended, at the end of the last resource.
            #expect(audiobook.navigator.state == .ended)
            #expect(audiobook.states.last == .ended)
            #expect(audiobook.navigator.playbackInfo.resourceIndex == lastTrackIndex)
            #expect(abs(audiobook.navigator.playbackInfo.time - trackDuration) < 0.1)
        }

        @Test("skipping past the end of the publication ends the playback")
        func skipPastEndOfPublication() async {
            // Given the first resource.
            await audiobook.goToResource(at: 0)

            // When skipping by more than the duration of the publication.
            await audiobook.navigator.seek(by: publicationDuration + 1)

            // Then the playback is ended in the last resource.
            #expect(audiobook.navigator.state == .ended)
            #expect(audiobook.states.last == .ended)
            #expect(audiobook.navigator.playbackInfo.resourceIndex == lastTrackIndex)
        }

        @Test("playing up to the end of the last resource ends the playback", .requiresPlayback)
        func playToEndOfLastResource() async {
            // Given a position shortly before the end of the last resource.
            await audiobook.goShortlyBeforeEnd()

            // When playing.
            audiobook.navigator.play()

            // Then the playback is ended after playing the remaining audio.
            await audiobook.waitForPlayback { $0.state == .ended }
            #expect(audiobook.states.contains(.playing))
            #expect(audiobook.navigator.state == .ended)
            #expect(audiobook.navigator.playbackInfo.resourceIndex == lastTrackIndex)
        }
    }

    @Suite("Reaching the end of another resource") @MainActor struct EndOfOtherResource {
        private let audiobook = Audiobook()

        @Test("seeking up to the end of the resource moves on to the next one")
        func seekToEndOfResource() async {
            // Given the first resource.
            await audiobook.goToResource(at: 0)

            // When seeking up to its end.
            await audiobook.navigator.seek(to: trackDuration)

            // Then the navigator moved on to the second resource, without
            // ending the playback.
            #expect(audiobook.navigator.playbackInfo.resourceIndex == 1)
            #expect(audiobook.navigator.state == .paused)
            #expect(!audiobook.states.contains(.ended))
        }

        @Test("a playback held by the delegate at the end of the resource is paused")
        func heldAtEndOfResource() async {
            // Given the first resource, and a delegate refusing to play the
            // next one.
            audiobook.playsNextResource = false
            await audiobook.goToResource(at: 0)

            // When seeking up to its end.
            await audiobook.navigator.seek(to: trackDuration)

            // Then the playback is paused in the first resource, not ended.
            #expect(audiobook.navigator.playbackInfo.resourceIndex == 0)
            #expect(audiobook.navigator.state == .paused)
            #expect(!audiobook.states.contains(.ended))
        }
    }

    @Suite("Audio session at the end of a resource") @MainActor struct AudioSessionAtEndOfResource {
        private let audioSession = RecordingAudioSessionManager()
        private let audiobook: Audiobook

        init() {
            audiobook = Audiobook(audioSession: audioSession)
        }

        @Test("playing on to the next resource never reports a pause", .requiresPlayback)
        func playOnToNextResource() async {
            // Given a position shortly before the end of the first resource.
            await audiobook.goShortlyBeforeEnd(ofResourceAt: 0)
            let reportCountBeforePlaying = audioSession.reportedPlaying.count

            // When playing up to the next resource, then pausing.
            audiobook.navigator.play()
            await audiobook.waitForPlayback { $0.state == .playing && $0.resourceIndex == 1 }
            audiobook.navigator.pause()

            // Then the audio session was told about the user's pause only, so
            // it is not released in the background at the end of the
            // resource.
            let reports = audioSession.reportedPlaying[reportCountBeforePlaying...]
            #expect(reports.first == true)
            #expect(reports.last == false)
            #expect(reports.dropLast().allSatisfy { $0 })
        }

        @Test("playing on to the queued next resource never reports a pause", .requiresPlayback)
        func playOnToQueuedResource() async throws {
            // Given a position shortly before the end of the first resource,
            // with the second one queued and preloaded.
            await audiobook.goToResource(at: 0)
            await audiobook.waitForQueuedItemPreload()
            let queuedItem = try #require(audiobook.navigator.player.items().last)
            await audiobook.navigator.seek(to: trackDuration - 0.3)
            let reportCountBeforePlaying = audioSession.reportedPlaying.count

            // When playing up to the queued resource, then pausing.
            audiobook.navigator.play()
            await audiobook.waitForPlayback { $0.state == .playing && $0.resourceIndex == 1 }
            audiobook.navigator.pause()

            // Then the queued item was played, and the audio session was told
            // about the user's pause only.
            #expect(audiobook.navigator.player.currentItem === queuedItem)
            #expect(audiobook.shouldPlayNextResourceCalls == [0])
            let reports = audioSession.reportedPlaying[reportCountBeforePlaying...]
            #expect(reports.first == true)
            #expect(reports.last == false)
            #expect(reports.dropLast().allSatisfy { $0 })
        }

        @Test("a playback held by the delegate at the end of the resource reports a pause", .requiresPlayback)
        func heldAtEndOfResource() async {
            // Given a position shortly before the end of the first resource,
            // and a delegate refusing to play the next one.
            audiobook.playsNextResource = false
            await audiobook.goShortlyBeforeEnd(ofResourceAt: 0)

            // When playing up to the end of the resource.
            audiobook.navigator.play()
            await audioSession.waitForReport(true)

            // Then the audio session is told that the playback stopped, in
            // the first resource.
            await audioSession.waitForReport(false)
            #expect(audiobook.navigator.playbackInfo.resourceIndex == 0)
        }

        @Test("playing up to the end of the publication reports a pause", .requiresPlayback)
        func playToEndOfPublication() async {
            // Given a position shortly before the end of the last resource.
            await audiobook.goShortlyBeforeEnd()

            // When playing up to the end of the publication.
            audiobook.navigator.play()
            await audioSession.waitForReport(true)

            // Then the audio session is told that the playback stopped.
            await audioSession.waitForReport(false)
            #expect(audiobook.navigator.state == .ended)
        }
    }

    @Suite("Once the playback is ended") @MainActor struct Ended {
        private let audiobook = Audiobook()

        /// Given a playback ended by seeking up to the end of the publication.
        init() async {
            await audiobook.goToResource(at: lastTrackIndex)
            await audiobook.navigator.seek(to: trackDuration)
            #expect(audiobook.navigator.state == .ended)
        }

        @Test("pausing and stopping keep it ended")
        func pauseAndStop() {
            // When pausing, then the playback is still ended.
            audiobook.navigator.pause()
            #expect(audiobook.navigator.state == .ended)

            // When stopping, then the playback is still ended.
            audiobook.navigator.stop()
            #expect(audiobook.navigator.state == .ended)
        }

        @Test("seeking back pauses it")
        func seekBack() async {
            // When skipping backward.
            await audiobook.navigator.seek(by: -1)

            // Then the playback is paused in the last resource.
            #expect(audiobook.navigator.state == .paused)
            #expect(audiobook.states.last == .paused)
            #expect(audiobook.navigator.playbackInfo.resourceIndex == lastTrackIndex)
        }

        @Test("jumping to a resource pauses it")
        func jump() async {
            // When jumping to another resource.
            await audiobook.goToResource(at: 1)

            // Then the playback is paused.
            #expect(audiobook.navigator.state == .paused)
            #expect(audiobook.states.last == .paused)
        }

        @Test("playing restarts from the beginning of the publication", .requiresPlayback)
        func play() async throws {
            // When playing.
            audiobook.navigator.play()

            // Then the first resource is playing from its start.
            let playback = try #require(
                await audiobook.waitForPlayback { $0.state == .playing && $0.resourceIndex == 0 }
            )
            #expect(playback.time < trackDuration / 2)
            audiobook.navigator.pause()
        }
    }

    @Suite("shouldPlayNextResource") @MainActor struct ShouldPlayNextResource {
        private let audiobook = Audiobook()

        @Test("is called at the end of each resource but the last one")
        func calledUnlessLastResource() async {
            // Given the first resource.
            await audiobook.goToResource(at: 0)

            // When skipping past the end of the publication.
            await audiobook.navigator.seek(by: publicationDuration + 1)

            // Then the delegate was asked for the first two resources only.
            #expect(audiobook.shouldPlayNextResourceCalls == [0, 1])
        }

        @Test("is not called after playing the last resource", .requiresPlayback)
        func notCalledAfterPlayingLastResource() async {
            // Given a position shortly before the end of the last resource.
            await audiobook.goShortlyBeforeEnd()

            // When playing up to the end of the publication.
            audiobook.navigator.play()
            await audiobook.waitForPlayback { $0.state == .ended }

            // Then the delegate was never asked.
            #expect(audiobook.shouldPlayNextResourceCalls.isEmpty)
        }
    }

    @Suite("Waiting for the audio session") @MainActor struct WaitingForAudioSession {
        private let audioSession = SuspendingAudioSessionManager()
        private let audiobook: Audiobook

        /// Given an audiobook opened at its second resource, with an audio
        /// session which is not ready yet.
        init() {
            audiobook = Audiobook(audioSession: audioSession, initialResourceIndex: 1)
        }

        @Test("playing is reported as loading at the initial location", .requiresPlayback)
        func play() async throws {
            // When playing.
            audiobook.navigator.play()

            // Then the playback is loading at the initial location.
            #expect(audiobook.navigator.state == .loading)
            let loading = try #require(await audiobook.waitForPlayback { $0.state == .loading })
            #expect(loading.resourceIndex == 1)
            #expect(loading.time == 0)

            // When the audio session is ready.
            audioSession.resume()

            // Then the initial resource is playing.
            let playing = try #require(await audiobook.waitForPlayback { $0.state == .playing })
            #expect(playing.resourceIndex == 1)
            audiobook.navigator.pause()
        }

        @Test("pausing cancels the pending play")
        func pause() async throws {
            // When playing, then pausing.
            audiobook.navigator.play()
            audiobook.navigator.pause()

            // Then the playback is paused.
            #expect(audiobook.navigator.state == .paused)
            #expect(audiobook.states.last == .paused)

            // When the audio session is ready.
            audioSession.resume()
            try await Task.sleep(nanoseconds: 200_000_000)

            // Then the playback is still paused.
            #expect(audiobook.navigator.state == .paused)
            #expect(!audiobook.states.contains(.playing))
        }

        @Test("toggling the playback cancels the pending play")
        func playPause() async throws {
            // When playing, then toggling the playback.
            audiobook.navigator.play()
            audiobook.navigator.playPause()

            // Then the playback is paused.
            #expect(audiobook.navigator.state == .paused)
            #expect(audiobook.states.last == .paused)

            // When the audio session is ready.
            audioSession.resume()
            try await Task.sleep(nanoseconds: 200_000_000)

            // Then the playback was not requested again.
            #expect(audiobook.navigator.state == .paused)
            #expect(!audiobook.states.contains(.playing))
        }
    }

    @Suite("Jumping to a temporal locator") @MainActor struct TemporalLocator {
        private let audiobook = Audiobook()

        @Test("seeks to the start of its temporal fragment", arguments: [
            ("t=1", 1),
            ("t=1.25", 1.25),
            ("t=npt:0:00:01", 1),
            ("t=00:01.5&track=audio", 1.5),
            ("t=0.5,1.5", 0.5),
            ("t=,1.5", 0),
        ] as [(URLFragment, Double)])
        func seeksToStart(fragment: URLFragment, expected: Double) async {
            // When jumping to a locator with a temporal fragment.
            await audiobook.go(toResourceAt: 1, fragments: [fragment], progression: 0.9)

            // Then the playback is at the start of the fragment, which wins
            // over the progression.
            #expect(audiobook.navigator.playbackInfo.resourceIndex == 1)
            #expect(abs(audiobook.navigator.playbackInfo.time - expected) < 0.1)
        }

        @Test("falls back on the progression without a valid temporal fragment", arguments: [
            "t=1:30",
            "t=10,",
            "start=1",
        ] as [URLFragment])
        func fallsBackOnProgression(fragment: URLFragment) async {
            // When jumping to a locator whose temporal fragment is invalid.
            await audiobook.go(toResourceAt: 1, fragments: [fragment], progression: 0.5)

            // Then the playback is at the progression.
            #expect(audiobook.navigator.playbackInfo.resourceIndex == 1)
            #expect(abs(audiobook.navigator.playbackInfo.time - trackDuration * 0.5) < 0.1)
        }

        @Test("the current location has a temporal position at the playback time")
        func currentLocation() async throws {
            // When jumping to a locator with a temporal fragment.
            await audiobook.go(toResourceAt: 1, fragments: ["t=1.25"])

            // Then the current location is a position at the playback time.
            let locations = try #require(audiobook.navigator.currentLocation?.locations)
            let temporal = try #require(locations.temporal)
            #expect(temporal == .position(TemporalPosition(time: audiobook.navigator.playbackInfo.time)!))
            #expect(abs(temporal.start - 1.25) < 0.1)
            #expect(locations.fragments == [temporal.fragment])
        }
    }

    @Suite("Queueing the next resource") @MainActor struct QueuedResource {
        private let audiobook = Audiobook()

        @Test("moving on to the next resource plays the queued item")
        func movingOnPlaysQueuedItem() async throws {
            // Given the first resource, with the second one queued.
            await audiobook.goToResource(at: 0)
            await audiobook.waitForQueuedItemPreload()
            let queuedItem = try #require(audiobook.navigator.player.items().last)

            // When seeking up to the end of the first resource.
            await audiobook.navigator.seek(to: trackDuration)

            // Then the queued item is played, and the third resource is
            // queued in turn.
            #expect(audiobook.navigator.playbackInfo.resourceIndex == 1)
            #expect(audiobook.navigator.player.currentItem === queuedItem)
            #expect(audiobook.navigator.queuedResourceIndex == 2)
        }

        @Test("moving on while the queued resource is still preloading loads it anew, and stops reading the queued one")
        func movingOnDuringPreload() async throws {
            // Given the first resource, with the second one queued but not
            // preloaded, as its data is held.
            let second = Tracks.throttled(duration: trackDuration, upTo: 0)
            let valve = try #require(second.resource.valve)
            let audiobook = Audiobook(tracks: .stubs([Tracks.silent, second, Tracks.silent]))
            await audiobook.goToResource(at: 0)
            let queuedItem = try #require(audiobook.navigator.player.items().last)
            #expect(await second.resource.wait(for: .started))

            // When moving on to the second resource.
            let navigator = audiobook.navigator
            let seek = Task { await navigator.seek(to: trackDuration) }
            await audiobook.wait { audiobook.navigator.playbackInfo.resourceIndex == 1 }

            // Then the queued item is dropped, and its read is stopped before
            // the data arrives.
            #expect(audiobook.navigator.player.currentItem !== queuedItem)
            #expect(!audiobook.navigator.player.items().contains { $0 === queuedItem })
            await audiobook.wait(timeout: 10) {
                second.resource.startedStreamCount - second.resource.activeStreamCount >= 1
            }

            // When the data arrives.
            valve.open()
            await seek.value

            // Then the new item is loaded.
            await audiobook.wait { audiobook.navigator.player.currentItem?.status == .readyToPlay }
            #expect(audiobook.navigator.playbackInfo.resourceIndex == 1)
            #expect(audiobook.loadingFailures.isEmpty)
        }

        @Test("nothing is queued while a paused seek moves on to the next resource")
        func notQueuedDuringSeek() async throws {
            // Given a long second resource, whose data is held.
            let second = Tracks.throttled(duration: 300, upTo: 0)
            let audiobook = Audiobook(tracks: .stubs([Tracks.silent, second, Tracks.silent]))
            await audiobook.goToResource(at: 0)

            // When moving on to it while paused.
            let navigator = audiobook.navigator
            let seek = Task { await navigator.seek(to: trackDuration) }
            await audiobook.wait { navigator.playbackInfo.resourceIndex == 1 }

            // Then the third resource is not queued before the second one loads.
            #expect(navigator.queuedResourceIndex == nil)
            try #require(second.resource.valve).open()
            await seek.value
        }

        @Test("jumping to another resource replaces the queued one")
        func jumpReplacesQueue() async throws {
            // Given the first resource, with the second one queued.
            await audiobook.goToResource(at: 0)
            let queuedItem = try #require(audiobook.navigator.player.items().last)

            // When jumping to the last resource.
            await audiobook.goToResource(at: lastTrackIndex)

            // Then the queued item is dropped.
            #expect(audiobook.navigator.playbackInfo.resourceIndex == lastTrackIndex)
            #expect(audiobook.navigator.player.currentItem !== queuedItem)
            #expect(audiobook.navigator.player.items().count == 1)
            #expect(audiobook.navigator.queuedResourceIndex == nil)

            // When jumping back to the first resource.
            await audiobook.goToResource(at: 0)

            // Then the second resource is queued again.
            #expect(audiobook.navigator.queuedResourceIndex == 1)
        }

        @Test("jumping away from a resource which is still downloading stops reading it", arguments: [1, lastTrackIndex])
        func jumpStopsReadingOutgoingResource(target: Int) async {
            // Given the first resource, whose download is held halfway, with
            // the second one queued and preloaded.
            let first = Tracks.throttled(duration: trackDuration, upTo: trackDuration / 2)
            let audiobook = Audiobook(tracks: .stubs([first, Tracks.silent, Tracks.silent]))
            await audiobook.goToResource(at: 0)
            await audiobook.waitForQueuedItemPreload()
            #expect(first.resource.activeStreamCount > 0)

            // When jumping to the queued resource, or to another one.
            await audiobook.goToResource(at: target)

            // Then the first resource is not read anymore, and this is not
            // reported as a failure.
            #expect(audiobook.navigator.playbackInfo.resourceIndex == target)
            await audiobook.wait(timeout: 5) { first.resource.activeStreamCount == 0 }
            #expect(audiobook.loadingFailures.isEmpty)
        }

        @Test(
            "the next resource waits until the current one is buffered far enough, or is close to its end, and is not loading",
            arguments: [
                (isLoading: false, bufferedAhead: 0.0, remaining: 300.0, queued: false),
                (isLoading: false, bufferedAhead: 19.0, remaining: nil, queued: false),
                (isLoading: false, bufferedAhead: 20.0, remaining: 300.0, queued: true),
                (isLoading: false, bufferedAhead: 0.0, remaining: 45.0, queued: true),
                (isLoading: false, bufferedAhead: 5.0, remaining: 5.0, queued: true),
                (isLoading: true, bufferedAhead: 20.0, remaining: 300.0, queued: false),
                (isLoading: true, bufferedAhead: 0.0, remaining: 45.0, queued: false),
            ] as [(isLoading: Bool, bufferedAhead: Double, remaining: Double?, queued: Bool)]
        )
        func queuedOnceBuffered(isLoading: Bool, bufferedAhead: Double, remaining: Double?, queued: Bool) {
            #expect(
                AudioNavigator.shouldQueueNextResource(
                    isLoading: isLoading,
                    bufferedAhead: bufferedAhead,
                    remaining: remaining
                ) == queued
            )
        }

        @Test("the next resource is queued only once the current one is buffered far enough")
        func queuedOnceCurrentIsBuffered() async throws {
            // Given a long first resource, delivered up to 5 seconds of audio.
            let first = Tracks.throttled(duration: 300, upTo: 5)
            let audiobook = Audiobook(tracks: .stubs([first, Tracks.silent, Tracks.silent]))
            let valve = try #require(first.resource.valve)

            // When playing it.
            await audiobook.goToResource(at: 0)
            audiobook.navigator.play()
            try await Task.sleep(seconds: 1.5)

            // Then the next resource is not queued.
            #expect(audiobook.navigator.queuedResourceIndex == nil)

            // When the rest of the first resource is delivered.
            valve.open()

            // Then the next resource is queued, long before the current one is
            // close to its end.
            await audiobook.wait(timeout: 30) { audiobook.navigator.queuedResourceIndex == 1 }
        }

        @Test("a queued resource which failed to preload is queued again, and plays when moving on")
        func queuedResourceSecondAttempt() async throws {
            // Given a second resource which cannot be read yet.
            let valve = StubResource.Valve(limit: 0)
            valve.fail(with: .access(.http(.timeout(nil))))
            let second = Tracks.throttled(duration: trackDuration, upTo: 0, valve: valve)
            let audiobook = Audiobook(tracks: .stubs([Tracks.silent, second, Tracks.silent]))

            // When it fails to preload once, then can be read.
            await audiobook.goToResource(at: 0)
            // Opens the valve before the second attempt starts.
            await audiobook.wait(pollInterval: 0.001) { audiobook.navigator.queueFailureCount > 0 }
            valve.open()

            // Then it is queued again, and preloaded.
            await audiobook.waitForQueuedItemPreload(timeout: 30)
            let queuedItem = try #require(audiobook.navigator.player.items().last)

            // And moving on to it plays the queued item, without reporting
            // the failure.
            await audiobook.navigator.seek(to: trackDuration)
            #expect(audiobook.navigator.playbackInfo.resourceIndex == 1)
            #expect(audiobook.navigator.player.currentItem === queuedItem)
            #expect(audiobook.loadingFailures.isEmpty)
        }

        @Test("a queued resource which keeps failing to preload is not queued again and again, and is loaded when moving on")
        func queuedResourcePreloadFailure() async throws {
            // Given a second resource which cannot be read yet.
            let valve = StubResource.Valve(limit: 0)
            valve.fail(with: .access(.http(.timeout(nil))))
            let second = Tracks.throttled(duration: trackDuration, upTo: 0, valve: valve)
            let audiobook = Audiobook(tracks: .stubs([Tracks.silent, second, Tracks.silent]))

            // When jumping to the first resource.
            await audiobook.goToResource(at: 0)

            // Then the second resource is dropped from the queue after
            // failing to preload, and is not read again and again.
            await audiobook.wait {
                audiobook.navigator.queueFailureCount == AudioNavigator.maxQueueAttempts
                    && audiobook.navigator.queuedResourceIndex == nil
            }
            let streamCount = second.resource.startedStreamCount
            try await Task.sleep(seconds: 1.5)
            #expect(second.resource.startedStreamCount == streamCount)
            #expect(audiobook.navigator.queuedResourceIndex == nil)
            #expect(audiobook.loadingFailures.isEmpty)

            // When the second resource can be read, and the playback moves on
            // to it.
            valve.open()
            await audiobook.navigator.seek(to: trackDuration)

            // Then it is loaded.
            #expect(audiobook.navigator.playbackInfo.resourceIndex == 1)
            await audiobook.wait { audiobook.navigator.player.currentItem?.status == .readyToPlay }
            #expect(audiobook.loadingFailures.isEmpty)
        }

        @Test("a loading failure of the queued resource is reported only once it is played")
        func queuedResourceFailure() async throws {
            // Given an audiobook whose second resource cannot be read, and the
            // first resource, with the second one queued.
            let audiobook = Audiobook(tracks: .failingTrack(at: 1, .access(.http(.security(nil)))))
            await audiobook.goToResource(at: 0)

            // Then preloading the queued resource reports nothing.
            try await Task.sleep(seconds: 0.5)
            #expect(audiobook.loadingFailures.isEmpty)

            // When the playback is held at the end of the first resource, then
            // played, which moves on to the second one.
            audiobook.playsNextResource = false
            await audiobook.navigator.seek(to: trackDuration)
            #expect(audiobook.loadingFailures.isEmpty)
            audiobook.navigator.play()

            // Then its failure is reported.
            let failure = try #require(await audiobook.waitForLoadingFailure())
            #expect(failure.error.isHTTPSecurityError)
            #expect(failure.href.string == "track2.wav")
        }
    }

    @Suite("Failing to load a resource") @MainActor struct LoadingFailure {
        @Test(
            "is reported to the delegate with the HREF of the resource",
            arguments: ["track.wav", "https://example.com/track.wav"]
        )
        func reported(href: String) async throws {
            // Given an audiobook whose resource is missing from the container.
            let audiobook = Audiobook(hrefs: [href], tracks: .missing)

            // When playing.
            audiobook.navigator.play()

            // Then the failure is reported with the HREF of the resource.
            let failure = try #require(await audiobook.waitForLoadingFailure())
            #expect(failure.href.string == href)
        }

        @Test("is reported once, with the error which occurred while reading the resource")
        func reportedWithReadError() async throws {
            // Given an audiobook whose resource cannot be read.
            let audiobook = Audiobook(
                hrefs: ["https://example.com/track.wav"],
                tracks: .failing(.access(.http(.security(nil))))
            )

            // When playing.
            audiobook.navigator.play()

            // Then the failure is reported with the read error and the HREF
            // of the resource.
            let failure = try #require(await audiobook.waitForLoadingFailure())
            #expect(failure.error.isHTTPSecurityError)
            #expect(failure.href.string == "https://example.com/track.wav")

            // And the failure of the player item it caused is not reported on
            // top of it.
            try await Task.sleep(nanoseconds: 500_000_000)
            #expect(audiobook.loadingFailures.count == 1)
        }

        @Test("pauses the playback and releases the audio session", .requiresPlayback)
        func pausesPlayback() async {
            // Given a playing audiobook whose last resource cannot be read.
            let audioSession = RecordingAudioSessionManager()
            let audiobook = Audiobook(
                audioSession: audioSession,
                tracks: .failingTrack(at: lastTrackIndex, .access(.http(.security(nil))))
            )
            audiobook.navigator.play()
            await audioSession.waitForReport(true)

            // When jumping to the failing resource.
            await audiobook.navigator.go(to: audiobook.navigator.readingOrder[lastTrackIndex])

            // Then the playback is paused, and the audio session is told so.
            _ = await audiobook.waitForLoadingFailure()
            await audiobook.waitForPlayback { $0.state == .paused }
            #expect(audioSession.reportedPlaying.last == false)
        }
    }

    @Suite("End of an item") struct EndOfItem {
        private let duration = CMTime(seconds: 1506.56, preferredTimescale: 1_000_000)

        @Test("is reached at or past the duration")
        func atDuration() {
            #expect(AudioNavigator.isAtEnd(duration, duration: duration))
            #expect(AudioNavigator.isAtEnd(duration + CMTime(seconds: 0.01, preferredTimescale: 1000), duration: duration))
        }

        @Test("is reached slightly before the duration, where a streamed MP3 can stop")
        func slightlyBeforeDuration() {
            let stop = duration - CMTime(seconds: 0.052, preferredTimescale: 1000)
            #expect(AudioNavigator.isAtEnd(stop, duration: duration))
        }

        @Test("is not reached earlier than the tolerance")
        func beforeTolerance() {
            let pause = duration - CMTime(seconds: 0.2, preferredTimescale: 1000)
            #expect(!AudioNavigator.isAtEnd(pause, duration: duration))
        }
    }
}

private extension Trait where Self == ConditionTrait {
    /// Skips a test waiting for the player to actually play audio when running
    /// on the CI, as the playback does not start on its runners.
    static var requiresPlayback: Self {
        .disabled(
            if: ProcessInfo.processInfo.environment["CI"] != nil,
            "The playback does not start on the CI runners"
        )
    }
}

private let trackCount = 3
private let trackDuration: Double = 2
private let lastTrackIndex = trackCount - 1
private let publicationDuration = Double(trackCount) * trackDuration

/// How the tracks of an `Audiobook` are served by its container.
private enum Tracks {
    /// The tracks are silent audio files.
    case silence
    /// The tracks are missing from the container.
    case missing
    /// Reading the tracks fails with the given error.
    case failing(ReadError)
    /// Each track is a resource of the given duration, in seconds.
    case stubs([(duration: Double, resource: StubResource)])
    /// Reading the track at the given index fails with the given error, the
    /// other ones are silent audio files.
    case failingTrack(at: Int, ReadError)

    /// A silent track of `duration` seconds, delivered up to `seconds` of
    /// audio until `valve` opens.
    static func throttled(duration: Double, upTo seconds: Double, valve: StubResource.Valve? = nil) -> (duration: Double, resource: StubResource) {
        let valve = valve ?? StubResource.Valve(limit: WAV.headerSize + Int(seconds * 16000))
        return (duration, StubResource(.throttled(WAV.silence(duration: duration), valve)))
    }

    /// A silent track of `trackDuration` seconds.
    static var silent: (duration: Double, resource: StubResource) {
        (trackDuration, StubResource(.serving(WAV.silence(duration: trackDuration))))
    }
}

/// A `Container` serving the given resources.
private struct ResourceContainer: Container, @unchecked Sendable {
    let sourceURL: AbsoluteURL? = nil
    let resources: [AnyURL: Resource]

    var entries: Set<AnyURL> {
        Set(resources.keys)
    }

    subscript(url: any URLConvertible) -> Resource? {
        resources[url.anyURL.normalized]
    }
}

/// A `Container` whose entries all fail to be read with `error`.
private struct FailingContainer: Container {
    let sourceURL: AbsoluteURL? = nil
    let entries: Set<AnyURL>
    let error: ReadError

    subscript(url: any URLConvertible) -> Resource? {
        entries.contains(url.anyURL.normalized) ? FailureResource(error: error) : nil
    }
}

private extension ReadError {
    var isHTTPSecurityError: Bool {
        if case .access(.http(.security)) = self {
            true
        } else {
            false
        }
    }
}

/// An audiobook of `trackCount` silent tracks played by a real
/// `AudioNavigator`, recording the events sent to its delegate.
@MainActor private final class Audiobook: AudioNavigatorDelegate {
    let navigator: AudioNavigator

    /// Answer to the navigator asking whether to play the next resource.
    var playsNextResource = true

    /// Playback states reported by the navigator.
    private(set) var states: [MediaPlaybackState] = []

    /// Playbacks reported by the navigator, buffered until they are waited
    /// for.
    private let playbacks: AsyncStream<MediaPlaybackInfo>
    private let playbacksContinuation: AsyncStream<MediaPlaybackInfo>.Continuation

    /// Indices of the resources for which the navigator asked whether to play
    /// the next one.
    private(set) var shouldPlayNextResourceCalls: [Int] = []

    typealias LoadingFailure = (href: AnyURL, error: ReadError)

    /// Resources which failed to load, as reported by the navigator.
    private(set) var loadingFailures: [LoadingFailure] = []

    /// Loading failures reported by the navigator, buffered until they are
    /// waited for.
    private let loadingFailuresStream: AsyncStream<LoadingFailure>
    private let loadingFailuresContinuation: AsyncStream<LoadingFailure>.Continuation

    /// - Parameter initialResourceIndex: Index in the reading order of the
    ///   resource the navigator starts from, instead of the first one.
    /// - Parameter hrefs: HREFs of the tracks in the reading order.
    /// - Parameter tracks: How the tracks are served by the container.
    init(
        audioSession: any AudioSessionManaging = NoopAudioSessionManager(),
        initialResourceIndex: Int? = nil,
        hrefs: [String]? = nil,
        tracks: Tracks = .silence
    ) {
        var durations = [Double](repeating: trackDuration, count: trackCount)
        if case let .stubs(stubs) = tracks {
            durations = stubs.map(\.duration)
        }
        let hrefs = hrefs ?? durations.indices.map { "track\($0 + 1).wav" }
        (playbacks, playbacksContinuation) = AsyncStream.makeStream()
        (loadingFailuresStream, loadingFailuresContinuation) = AsyncStream.makeStream()

        let urls = hrefs.map { AnyURL(string: $0)! }
        func silentTracks(_ urls: [AnyURL]) -> DataContainer {
            DataContainer(
                entries: Dictionary(uniqueKeysWithValues: urls.map { ($0, WAV.silence(duration: trackDuration)) })
            )
        }
        let container: any Container = switch tracks {
        case .silence:
            silentTracks(urls)
        case .missing:
            DataContainer(entries: [:])
        case let .failing(error):
            FailingContainer(entries: Set(urls), error: error)
        case let .stubs(stubs):
            ResourceContainer(resources: Dictionary(uniqueKeysWithValues: zip(urls, stubs.map(\.resource))))
        case let .failingTrack(index, error):
            CompositeContainer(
                FailingContainer(entries: [urls[index]], error: error),
                silentTracks(urls.enumerated().filter { $0.offset != index }.map(\.element))
            )
        }
        let publication = Publication(
            manifest: Manifest(
                metadata: Metadata(conformsTo: [.audiobook], title: "Audiobook"),
                readingOrder: zip(hrefs, durations).map {
                    Link(href: $0, mediaType: .wav, duration: $1)
                }
            ),
            container: container
        )

        navigator = AudioNavigator(
            publication: publication,
            initialLocation: initialResourceIndex.flatMap {
                publication.locator(for: publication.readingOrder[$0])
            },
            audioSession: audioSession
        )
        navigator.delegate = self
    }

    /// Jumps to the start of the resource at `index` in the reading order.
    func goToResource(at index: Int) async {
        #expect(await navigator.go(to: navigator.readingOrder[index]))
    }

    /// Jumps to a locator in the resource at `index` in the reading order.
    func go(toResourceAt index: Int, fragments: [URLFragment], progression: Double? = nil) async {
        let link = navigator.readingOrder[index]
        let locator = Locator(
            href: link.url(),
            mediaType: .wav,
            locations: .init(fragments: fragments, progression: progression)
        )
        #expect(await navigator.go(to: locator))
    }

    /// Jumps shortly before the end of the resource at `index`, the last one
    /// by default, so that playing reaches its end quickly.
    func goShortlyBeforeEnd(ofResourceAt index: Int = lastTrackIndex) async {
        await goToResource(at: index)
        // Long enough for the playback to be reported while tests run in
        // parallel on a busy machine.
        await navigator.seek(to: trackDuration - 1)
    }

    /// Waits for the navigator to report a playback matching `condition`, or
    /// fails the test after `timeout` seconds.
    ///
    /// The playbacks reported before waiting are checked too.
    @discardableResult
    func waitForPlayback(
        timeout: TimeInterval = .testTimeout,
        sourceLocation: SourceLocation = #_sourceLocation,
        where condition: @escaping @Sendable (MediaPlaybackInfo) -> Bool
    ) async -> MediaPlaybackInfo? {
        guard let playback = await playbacks.first(within: timeout, where: condition) else {
            Issue.record("Timed out waiting for the playback", sourceLocation: sourceLocation)
            return nil
        }
        return playback
    }

    /// Waits until `condition` is true, or fails the test after `timeout`
    /// seconds.
    func wait(
        timeout: TimeInterval = .testTimeout,
        pollInterval: TimeInterval = 0.05,
        sourceLocation: SourceLocation = #_sourceLocation,
        until condition: () -> Bool
    ) async {
        let deadline = Date(timeIntervalSinceNow: timeout)
        while !condition() {
            guard Date() < deadline else {
                Issue.record("Timed out waiting for the condition", sourceLocation: sourceLocation)
                return
            }
            try? await Task.sleep(seconds: pollInterval)
        }
    }

    /// Waits until the asset of the queued item is preloaded, so that moving
    /// on plays the queued item.
    func waitForQueuedItemPreload(timeout: TimeInterval = .testTimeout, sourceLocation: SourceLocation = #_sourceLocation) async {
        await wait(timeout: timeout, sourceLocation: sourceLocation) {
            guard
                navigator.queuedResourceIndex != nil,
                let item = navigator.player.items().dropFirst().first,
                case .loaded = item.asset.status(of: .duration)
            else {
                return false
            }
            return true
        }
    }

    /// Waits for the navigator to report a resource which failed to load, or
    /// fails the test after `timeout` seconds.
    ///
    /// The failures reported before waiting are checked too.
    func waitForLoadingFailure(
        timeout: TimeInterval = .testTimeout,
        sourceLocation: SourceLocation = #_sourceLocation
    ) async -> LoadingFailure? {
        guard let failure = await loadingFailuresStream.first(within: timeout) else {
            Issue.record("Timed out waiting for a loading failure", sourceLocation: sourceLocation)
            return nil
        }
        return failure
    }

    func navigator(_ navigator: AudioNavigator, playbackDidChange info: MediaPlaybackInfo) {
        states.append(info.state)
        playbacksContinuation.yield(info)
    }

    func navigator(_ navigator: AudioNavigator, shouldPlayNextResource info: MediaPlaybackInfo) -> Bool {
        shouldPlayNextResourceCalls.append(info.resourceIndex)
        return playsNextResource
    }

    func navigator(_ navigator: Navigator, presentError error: NavigatorError) {}

    func navigator(_ navigator: Navigator, didFailToLoadResourceAt href: AnyURL, withError error: ReadError) {
        loadingFailures.append((href, error))
        loadingFailuresContinuation.yield((href, error))
    }
}
