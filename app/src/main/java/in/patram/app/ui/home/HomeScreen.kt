package `in`.patram.app.ui.home

import android.content.res.Configuration
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.unit.dp
import `in`.patram.app.R
import `in`.patram.app.ui.components.PatramIcon
import `in`.patram.app.ui.theme.PatramTheme

@Composable
internal fun HomeScreen(
    state: HomeUiState,
    onScan: () -> Unit,
    onImport: () -> Unit,
    onSettings: () -> Unit,
    onDocument: (String) -> Unit,
    onSearchChange: (String) -> Unit,
    onSearchToggle: () -> Unit,
) {
    Scaffold(
        topBar = { HomeTopBar(state, onSearchToggle, onSearchChange, onSettings) },
    ) { padding ->
        Box(
            modifier = Modifier.fillMaxSize().padding(padding).consumeWindowInsets(padding).imePadding(),
            contentAlignment = Alignment.TopCenter,
        ) {
            LazyColumn(
                modifier = Modifier.widthIn(max = 680.dp).fillMaxSize(),
                contentPadding = PaddingValues(start = 24.dp, end = 24.dp, top = 12.dp, bottom = 32.dp),
                verticalArrangement = Arrangement.spacedBy(20.dp),
            ) {
                item(key = "intro") {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(stringResource(R.string.brand_tagline), style = MaterialTheme.typography.headlineMedium, modifier = Modifier.semantics { heading() })
                        Text(stringResource(R.string.home_intro), style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
                item(key = "scan") { ScanAction(onScan) }
                item(key = "import") { ImportAction(onImport) }
                item(key = "recent-heading") {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(top = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Text(stringResource(R.string.recent_documents), style = MaterialTheme.typography.titleLarge, modifier = Modifier.semantics { heading() })
                        PatramIcon(R.drawable.ic_document, null, Modifier.size(20.dp))
                    }
                }
                if (state.hasLoadError) {
                    item(key = "library-error") {
                        Text(stringResource(R.string.page_library_error), color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodyMedium)
                    }
                }
                if (state.documents.isEmpty() && !state.hasLoadError) {
                    item(key = "empty") { EmptyDocuments(state) }
                } else {
                    items(items = state.documents, key = { it.id }) { document ->
                        DocumentRow(document = document, onClick = { onDocument(document.id) })
                    }
                }
                item(key = "footer") {
                    Text(
                        stringResource(R.string.empty_hint),
                        modifier = Modifier.fillMaxWidth().padding(top = 4.dp),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                    )
                }
            }
        }
    }
}

@Preview(name = "Home - light", showBackground = true)
@Preview(name = "Home - dark", showBackground = true, uiMode = Configuration.UI_MODE_NIGHT_YES)
@Preview(name = "Home - large text", showBackground = true, fontScale = 1.6f, widthDp = 360, heightDp = 800)
@Composable
private fun HomePreview() {
    PatramTheme {
        HomeScreen(HomeUiState(), {}, {}, {}, {}, {}, {})
    }
}
