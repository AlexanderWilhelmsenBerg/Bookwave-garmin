using Toybox.Lang;

class PlaybackSnapshot {
    var protocolVersion;
    var profileId;
    var bookId;
    var title;
    var author;
    var chapterTitle;
    var chapterPositionMs;
    var chapterDurationMs;
    var positionMs;
    var durationMs;
    var updatedAt;
    var playing;
    var source;

    function initialize(values) {
        protocolVersion = values["protocolVersion"];
        profileId = values["profileId"];
        bookId = values["bookId"];
        title = values["title"];
        author = values["author"];
        chapterTitle = values["chapterTitle"];
        var chapterPosition = values["chapterPositionMs"];
        var chapterDuration = values["chapterDurationMs"];
        var hasChapter = SnapshotCodec.isInteger(chapterPosition) && SnapshotCodec.isInteger(chapterDuration)
            && chapterPosition >= 0 && chapterDuration > 0 && chapterPosition <= chapterDuration;
        chapterPositionMs = hasChapter ? chapterPosition : null;
        chapterDurationMs = hasChapter ? chapterDuration : null;
        positionMs = values["positionMs"];
        durationMs = values["durationMs"];
        updatedAt = values["updatedAt"];
        playing = values["playing"];
        source = values["source"];
    }

    function toDictionary() {
        return {
            "protocolVersion" => protocolVersion,
            "profileId" => profileId,
            "bookId" => bookId,
            "title" => title,
            "author" => author,
            "chapterTitle" => chapterTitle,
            "chapterPositionMs" => chapterPositionMs,
            "chapterDurationMs" => chapterDurationMs,
            "positionMs" => positionMs,
            "durationMs" => durationMs,
            "updatedAt" => updatedAt,
            "playing" => playing,
            "source" => source
        };
    }
}
