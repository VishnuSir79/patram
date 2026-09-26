package `in`.patram.app

import android.app.Application
import `in`.patram.app.core.AppContainer

class PatramApplication : Application() {
    lateinit var container: AppContainer
        private set

    override fun onCreate() {
        super.onCreate()
        container = AppContainer(this)
    }
}
