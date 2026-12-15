using Toybox.Test;

(:test)
function feedAddsChapterTimingOnlyWithAValidPair(logger) {
    var data = {"title" => "Fixture", "chapterTitle" => "Part one", "positionMs" => 100, "durationMs" => 200,
        "updatedAt" => 1000, "playing" => true, "chapterPositionMs" => 20, "chapterDurationMs" => 50};
    var accepted = new PlaybackSnapshot(data);
    Test.assert(BookWaveFeed.encodePhone(accepted.toDictionary(), true)
        .equals("2|PHONE|1000|-1|playing|100|200|authorized|Fixture|Part one|20|50"));
    data["chapterPositionMs"] = 60;
    var legacy = new PlaybackSnapshot(data);
    Test.assert(BookWaveFeed.encodePhone(legacy.toDictionary(), true)
        .equals("1|PHONE|1000|-1|playing|100|200|authorized|Fixture|Part one"));
    return true;
}
