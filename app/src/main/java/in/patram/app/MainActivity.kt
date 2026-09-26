package `in`.patram.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import `in`.patram.app.ui.PatramApp
import `in`.patram.app.ui.theme.PatramTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // SystemBarStyle.auto follows system dark mode, including navigation-bar contrast.
        enableEdgeToEdge()
        val container = (application as PatramApplication).container
        setContent {
            PatramTheme {
                PatramApp(container = container)
            }
        }
    }
}
