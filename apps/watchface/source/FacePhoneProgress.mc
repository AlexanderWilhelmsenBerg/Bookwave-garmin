using Toybox.Application;
using Toybox.Background;
using Toybox.Communications;
using Toybox.Lang;
using Toybox.System;
using Toybox.Time;

// Separate from the Companion handshake. The face stores only numbers and playback state.
(:background)
module FacePhoneProgress {
    const KEY = "phone.progress.v1";
    const MAX_AGE_MS = 1800000l;
    const MAX_CLOCK_SKEW_MS = 5000l;

    function validPercent(value) {
        return value instanceof Lang.Number && value >= 0 && value <= 100;
    }

    function projection(message, prior, now) {
        if (!(message instanceof Lang.Dictionary) || message["v"] != 1) {
            return null;
        }
        var at = message["at"];
        if (!(at instanceof Lang.Long || at instanceof Lang.Number) || at <= 0 || at > now + MAX_CLOCK_SKEW_MS
            || now - at > MAX_AGE_MS) {
            return null;
        }
        var clear = message["clear"];
        if (!(clear instanceof Lang.Boolean)) {
            return null;
        }
        if (prior != null && prior["at"] <= now + MAX_CLOCK_SKEW_MS) {
            if (at < prior["at"] || (at == prior["at"] && !clear)) {
                return null;
            }
            if (at == prior["at"] && prior["clear"]) {
                return null;
            }
        }
        if (clear) {
            return {"at" => at, "clear" => true};
        }
        var book = message["book"];
        var chapter = message["chapter"];
        var playing = message["playing"];
        if (!(playing instanceof Lang.Boolean) || (book != null && !validPercent(book))
            || (chapter != null && !validPercent(chapter)) || (book == null && chapter == null)) {
            return null;
        }
        return {"at" => at, "clear" => false, "book" => book, "chapter" => chapter, "playing" => playing};
    }

    function current() {
        try {
            return Application.Storage.getValue(KEY);
        } catch (unavailable) {
            return null;
        }
    }

    function visible(value, now) {
        if (value == null || value["clear"] || now - value["at"] > MAX_AGE_MS
            || value["at"] > now + MAX_CLOCK_SKEW_MS) {
            return null;
        }
        return {:book => value["book"], :chapter => value["chapter"], :source => "PHONE",
            :state => value["playing"] ? "playing" : "paused", :observed => value["at"], :event => null};
    }
}

(:background)
class FacePhoneProgressService extends System.ServiceDelegate {
    function initialize() {
        ServiceDelegate.initialize();
    }

    function onPhoneAppMessage(message as Communications.PhoneAppMessage) as Void {
        var updated = false;
        try {
            var now = Time.now().value().toLong() * 1000l + 999l;
            var next = FacePhoneProgress.projection(message.data, FacePhoneProgress.current(), now);
            if (next != null) {
                Application.Storage.setValue(FacePhoneProgress.KEY, next);
                updated = true;
            }
        } catch (unavailable) {
            // A failed durable write must not be represented as a published reading.
        }
        Background.exit(updated);
    }
}
