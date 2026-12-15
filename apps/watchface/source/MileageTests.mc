using Toybox.Test;
using Toybox.Application;

(:test)
function mileageIsoWeekUsesThursdayAcrossYears(logger) {
    Test.assertEqual(53, MileageData.isoWeek(2021, 1, 1, 6));
    Test.assertEqual(1, MileageData.isoWeek(2024, 12, 30, 2));
    Test.assertEqual(9, MileageData.isoWeek(2024, 2, 29, 5));
    return true;
}

(:test)
function mileageReadsLegacyAndChapterFeed(logger) {
    var phone = MileageData.playback("1|PHONE|1000|-1|paused|64|100|authorized|Book|Chapter", 1100l);
    Test.assertEqual(64, phone[:book]);
    Test.assert(phone[:chapter] == null);
    var watch = MileageData.playback("2|GARMIN|1050|1050|playing|64|100|authorized|Book||28|100", 1100l);
    Test.assertEqual(28, watch[:chapter]);
    Test.assertEqual(watch, MileageData.selectPlayback(phone, watch));
    return true;
}

(:test)
function mileageRejectsRedactedStaleAndMalformedPlayback(logger) {
    Test.assert(MileageData.playback("1|PHONE|1000|-1|paused|64|100|redacted|Book|Chapter", 1100l) == null);
    Test.assert(MileageData.playback("1|PHONE|1000|-1|paused|64|100|authorized|Book|Chapter", 1810000l) == null);
    Test.assert(MileageData.playback("1|PHONE|2000|-1|playing|64|100|authorized|Book|Chapter", 1100l) == null);
    Test.assert(MileageData.playback("1|PHONE|1000|-1|paused|6x|100|authorized|Book|Chapter", 1100l) == null);
    Test.assert(MileageData.playback("3|PHONE|1000|-1|paused|64|100|authorized|Book|Chapter", 1100l) == null);
    return true;
}

(:test)
function mileageLabelsFreshYrReading(logger) {
    Test.assertEqual("Stavanger · -6°C · Yr", MileageData.yrWeather("YR1|1000|-6|Stavanger", 1200));
    Test.assertEqual("0°C · Yr", MileageData.yrWeather("YR1|1000|0|", 1200));
    Test.assert(MileageData.yrWeather("YR1|1000|-6|Stavanger", 8300) == null);
    Test.assert(MileageData.yrWeather("YR1|1000|6x|Stavanger", 1200) == null);
    return true;
}

(:test)
function faceRejectsQueuedProgressAfterClear(logger) {
    var oldProgress = {"v" => 1, "at" => 1000l, "clear" => false, "book" => 42, "chapter" => 30, "playing" => true};
    var first = FacePhoneProgress.projection(oldProgress, null, 1100l);
    // Garmin's object store can persist strings but rejects Symbol keys inside dictionaries.
    var key = "test.phone.progress";
    try {
        Application.Storage.setValue(key, first);
        first = Application.Storage.getValue(key);
    } finally {
        Application.Storage.deleteValue(key);
    }
    Test.assertEqual(30, FacePhoneProgress.visible(first, 1100l)[:chapter]);
    var clear = FacePhoneProgress.projection({"v" => 1, "at" => 1100l, "clear" => true}, first, 1100l);
    Test.assert(FacePhoneProgress.visible(clear, 1100l) == null);
    Test.assert(FacePhoneProgress.projection(oldProgress, clear, 1100l) == null);
    oldProgress["at"] = 1100l;
    Test.assert(FacePhoneProgress.projection(oldProgress, clear, 1100l) == null);
    oldProgress["at"] = 1101l;
    var next = FacePhoneProgress.projection(oldProgress, clear, 1101l);
    Test.assertEqual(42, FacePhoneProgress.visible(next, 1101l)[:book]);
    Test.assert(FacePhoneProgress.visible(next, 1820000l) == null);
    return true;
}
