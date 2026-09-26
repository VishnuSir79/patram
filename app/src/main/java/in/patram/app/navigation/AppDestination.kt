package `in`.patram.app.navigation

/** Internal destinations only. Add validated document IDs with the persistence phase. */
internal enum class AppDestination(val route: String) {
    Home("home"),
    Scanner("scanner"),
    DocumentEditor("document/editor"),
    DocumentViewer("document/viewer"),
    Settings("settings"),
}
