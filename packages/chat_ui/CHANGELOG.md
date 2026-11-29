# Changelog

## [Unreleased]

- A photo, video or GIF sent as a file opens the media viewer
  (`ChatMediaFilter.shownAs`, from its descriptor's form), paged with its
  message's pictures alone; any other file still opens elsewhere.

- The chat-wide media viewer: a tap on a photo, video or GIF pages through
  the whole chat's list of its kind (`ChatMediaViewer.open`), over the chat's
  media lists (`ChatMediaHistory`, `ScanningChatMediaHistory`,
  `ChatMessageArchive`) and the gallery that windows them
  (`ChatMediaGallery`). A message on its way and a link preview's media page
  alone; the strip shows the pictures of the message shown.
