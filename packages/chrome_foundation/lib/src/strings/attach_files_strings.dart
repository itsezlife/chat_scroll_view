import 'package:meta/meta.dart';

/// A title with the line under it.
typedef AttachFilesText = ({String title, String text});

/// The words of the attach sheet's **file browser** and its file rows: the
/// **file roots**, the **recent files**, the search, the states without a
/// file, and a file's size and date.
@immutable
final class AttachFilesStrings {
  /// File browser strings with every member given.
  const AttachFilesStrings({
    required this.title,
    required this.back,
    required this.search,
    required this.clearSearch,
    required this.closeSearch,
    required this.sortByDate,
    required this.sortByName,
    required this.storage,
    required this.removable,
    required this.appFolder,
    required this.gallery,
    required this.folder,
    required this.pickedElsewhere,
    required this.sentFiles,
    required this.filesByName,
    required this.loading,
    required this.noFiles,
    required this.emptyFolder,
    required this.noResultsTitle,
    required this.noResultsText,
    required this.searchFailedTitle,
    required this.searchFailedText,
    required this.noAccessTitle,
    required this.accessNeeded,
    required this.accessDenied,
    required this.accessGone,
    required this.byte,
    required this.kilobyte,
    required this.megabyte,
    required this.gigabyte,
    required this.decimalMark,
    required this.date,
  });

  // --- Header and search ---

  /// The header over the roots ("Select File").
  final String title;

  /// The header's back button ("Back").
  final String back;

  /// The search button, and the hint of an empty search field ("Search").
  final String search;

  /// The button that empties the search field ("Clear").
  final String clearSearch;

  /// The button that closes the search ("Close search").
  final String closeSearch;

  /// The sort button while it leads to the files by date ("Sort by date").
  final String sortByDate;

  /// The sort button while it leads to the files by name ("Sort by name").
  final String sortByName;

  // --- Roots ---

  /// The device's storage, and what is in it.
  final AttachFilesText storage;

  /// A card or a drive the system gave no name, and what is in it.
  final AttachFilesText removable;

  /// The app's own folder, and what is in it.
  final AttachFilesText appFolder;

  /// The gallery, its items sent as files.
  final AttachFilesText gallery;

  /// The line under a folder's name ("Folder").
  final String folder;

  // --- Recent files ---

  /// The header of the selected files that are not among the recent ones
  /// ("Selected files").
  final String pickedElsewhere;

  /// The header of files sent before ("Recently sent files").
  final String sentFiles;

  /// The header of recent files by name ("Files A–Z").
  final String filesByName;

  /// What a screen reader says for files that load ("Loading files").
  final String loading;

  // --- Without a file ---

  /// The roots without a recent file.
  final AttachFilesText noFiles;

  /// A folder with nothing in it.
  final AttachFilesText emptyFolder;

  /// A search that found nothing ("No results").
  final String noResultsTitle;

  /// The line under it, for the query searched for.
  final String Function(String query) noResultsText;

  /// A search that did not run ("Search failed").
  final String searchFailedTitle;

  /// The line under it.
  final String searchFailedText;

  /// A root that does not open ("No access").
  final String noAccessTitle;

  /// The line under it while the user was not asked yet.
  final String accessNeeded;

  /// The line under it once the user refused.
  final String accessDenied;

  /// The line under it for a storage that is not there any more.
  final String accessGone;

  // --- A file's size and date ---

  /// The unit below a kilobyte ("B").
  final String byte;

  /// 1024 bytes ("KB").
  final String kilobyte;

  /// 1024 kilobytes ("MB").
  final String megabyte;

  /// 1024 megabytes ("GB").
  final String gigabyte;

  /// Between the whole part and the fraction of a size (".").
  final String decimalMark;

  /// The local day a file last changed, short ("09.01.26").
  final String Function(DateTime local) date;
}
