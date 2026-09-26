package `in`.patram.app.navigation

/** Only stable internal page identifiers enter navigation; never file paths or gallery URIs. */
internal enum class AppDestination(val route: String) {
    Home("home"),
    Scanner("scanner?entry={entry}"),
    DocumentEditor("document/editor"),
    DocumentViewer("document/viewer?pageId={pageId}"),
    Settings("settings"),
}
