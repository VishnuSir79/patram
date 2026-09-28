package `in`.patram.app

import android.content.Context
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.StandardIntegrityException
import com.google.android.play.core.integrity.StandardIntegrityManager
import com.google.android.play.core.integrity.model.StandardIntegrityErrorCode

internal class PlayIntegrityProcessor(context: Context) {
    private val manager = IntegrityManagerFactory.createStandard(context.applicationContext)
    private val lock = Any()

    private var provider: StandardIntegrityManager.StandardIntegrityTokenProvider? = null
    private var preparedProjectNumber: Long? = null
    private var preparationInFlight = false
    private val preparationCallbacks = mutableListOf<PreparationCallback>()

    fun prepare(
        cloudProjectNumber: Long,
        onSuccess: () -> Unit,
        onFailure: (Int) -> Unit,
    ) {
        require(cloudProjectNumber > 0)
        synchronized(lock) {
            if (provider != null && preparedProjectNumber == cloudProjectNumber) {
                onSuccess()
                return
            }
            preparationCallbacks.add(PreparationCallback(onSuccess, onFailure))
            if (preparationInFlight && preparedProjectNumber == cloudProjectNumber) {
                return
            }
            provider = null
            preparedProjectNumber = cloudProjectNumber
            preparationInFlight = true
        }
        manager.prepareIntegrityToken(
            StandardIntegrityManager.PrepareIntegrityTokenRequest.builder()
                .setCloudProjectNumber(cloudProjectNumber)
                .build(),
        ).addOnSuccessListener { prepared ->
            val callbacks = synchronized(lock) {
                provider = prepared
                preparationInFlight = false
                preparationCallbacks.toList().also { preparationCallbacks.clear() }
            }
            callbacks.forEach { callback -> callback.onSuccess() }
        }.addOnFailureListener { error ->
            val code = (error as? StandardIntegrityException)?.errorCode
                ?: StandardIntegrityErrorCode.INTERNAL_ERROR
            val callbacks = synchronized(lock) {
                provider = null
                preparationInFlight = false
                preparationCallbacks.toList().also { preparationCallbacks.clear() }
            }
            callbacks.forEach { callback -> callback.onFailure(code) }
        }
    }

    fun requestToken(
        cloudProjectNumber: Long,
        requestHash: String,
        onSuccess: (String) -> Unit,
        onFailure: (Int) -> Unit,
    ) {
        require(cloudProjectNumber > 0)
        require(requestHash.matches(REQUEST_HASH_PATTERN))
        requestPreparedToken(
            cloudProjectNumber = cloudProjectNumber,
            requestHash = requestHash,
            retryInvalidProvider = true,
            onSuccess = onSuccess,
            onFailure = onFailure,
        )
    }

    fun close() {
        synchronized(lock) {
            provider = null
            preparedProjectNumber = null
            preparationInFlight = false
            preparationCallbacks.clear()
        }
    }

    private fun requestPreparedToken(
        cloudProjectNumber: Long,
        requestHash: String,
        retryInvalidProvider: Boolean,
        onSuccess: (String) -> Unit,
        onFailure: (Int) -> Unit,
    ) {
        val prepared = synchronized(lock) {
            provider.takeIf { preparedProjectNumber == cloudProjectNumber }
        }
        if (prepared == null) {
            prepare(
                cloudProjectNumber = cloudProjectNumber,
                onSuccess = {
                    requestPreparedToken(
                        cloudProjectNumber = cloudProjectNumber,
                        requestHash = requestHash,
                        retryInvalidProvider = retryInvalidProvider,
                        onSuccess = onSuccess,
                        onFailure = onFailure,
                    )
                },
                onFailure = onFailure,
            )
            return
        }
        prepared.request(
            StandardIntegrityManager.StandardIntegrityTokenRequest.builder()
                .setRequestHash(requestHash)
                .build(),
        ).addOnSuccessListener { response ->
            val token = response.token()
            if (token.isBlank()) {
                onFailure(StandardIntegrityErrorCode.INTERNAL_ERROR)
            } else {
                onSuccess(token)
            }
        }.addOnFailureListener { error ->
            val code = (error as? StandardIntegrityException)?.errorCode
                ?: StandardIntegrityErrorCode.INTERNAL_ERROR
            if (
                retryInvalidProvider &&
                code == StandardIntegrityErrorCode.INTEGRITY_TOKEN_PROVIDER_INVALID
            ) {
                synchronized(lock) {
                    provider = null
                }
                requestPreparedToken(
                    cloudProjectNumber = cloudProjectNumber,
                    requestHash = requestHash,
                    retryInvalidProvider = false,
                    onSuccess = onSuccess,
                    onFailure = onFailure,
                )
            } else {
                onFailure(code)
            }
        }
    }

    private data class PreparationCallback(
        val onSuccess: () -> Unit,
        val onFailure: (Int) -> Unit,
    )

    private companion object {
        val REQUEST_HASH_PATTERN = Regex("^[A-Fa-f0-9]{64}$")
    }
}
