import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The attach strings as the media set's library grid takes them: one set of
/// words for the Gallery page and the **file browser**'s gallery level.
abstract final class AttachLibraryLabels {
  /// The grid's words.
  static LibraryGridLabels gridOf(AttachStrings strings) => LibraryGridLabels(
    photo: strings.libraryPhoto,
    video: strings.libraryVideo,
    open: strings.libraryOpen,
    select: strings.librarySelect,
    camera: strings.libraryCamera,
    highQuality: strings.libraryHighQuality,
    edited: strings.libraryEdited,
  );

  /// The words of the library's access states, banners and albums.
  static LibraryPickerLabels statesOf(AttachStrings strings) =>
      LibraryPickerLabels(
        allMedia: strings.albumAllMedia,
        allPhotos: strings.albumAllPhotos,
        allVideos: strings.albumAllVideos,
        cameraAlbum: strings.albumCamera,
        favourites: strings.albumFavourites,
        empty: strings.libraryEmpty,
        failed: strings.libraryFailed,
        retry: strings.libraryRetry,
        deniedTitle: strings.libraryDeniedTitle,
        deniedText: strings.libraryNoAccess,
        allowAccess: strings.libraryAllowAccess,
        openSettings: strings.libraryOpenSettings,
        camera: strings.libraryCamera,
        restricted: strings.libraryRestricted,
        limitedText: strings.libraryLimited,
        manage: strings.libraryManage,
        selectMore: strings.librarySelectMore,
        changeSettings: strings.libraryChangeSettings,
        partialText: strings.libraryPartial,
        cameraDeniedText: strings.libraryCameraDenied,
      );
}
