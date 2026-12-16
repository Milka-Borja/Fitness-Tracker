package com.tuinstituto.fitness_tracker

import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import java.util.concurrent.Executor

class MainActivity : FlutterFragmentActivity(), BiometricHostApi {
    private lateinit var executor: Executor
    private var pendingBiometricResult:
        ((Result<BiometricOperationResult>) -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        executor = ContextCompat.getMainExecutor(this)
        BiometricHostApi.setUp(flutterEngine.dartExecutor.binaryMessenger, this)
    }

    override fun checkBiometricSupport(): Boolean {
        return BiometricManager.from(this).canAuthenticate(
            BiometricManager.Authenticators.BIOMETRIC_STRONG
        ) == BiometricManager.BIOMETRIC_SUCCESS
    }

    override fun authenticate(
        callback: (Result<BiometricOperationResult>) -> Unit
    ) {
        if (pendingBiometricResult != null) {
            callback(
                Result.failure(
                    FlutterError(
                        "AUTHENTICATION_IN_PROGRESS",
                        "Ya hay una autenticación biométrica en curso"
                    )
                )
            )
            return
        }
        if (!checkBiometricSupport()) {
            callback(
                Result.success(
                    BiometricOperationResult(false, "Biometría no disponible")
                )
            )
            return
        }

        pendingBiometricResult = callback
        try {
            showBiometricPrompt()
        } catch (error: Exception) {
            val pendingCallback = pendingBiometricResult
            pendingBiometricResult = null
            pendingCallback?.invoke(Result.failure(error))
        }
    }

    private fun showBiometricPrompt() {
        val promptInfo = BiometricPrompt.PromptInfo.Builder()
            .setTitle("Autenticación Biométrica")
            .setSubtitle("Usa tu huella dactilar")
            .setDescription("Coloca tu dedo en el sensor")
            .setNegativeButtonText("Cancelar")
            .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
            .build()

        val biometricPrompt = BiometricPrompt(
            this,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(
                    result: BiometricPrompt.AuthenticationResult
                ) {
                    super.onAuthenticationSucceeded(result)
                    completeBiometricRequest(
                        BiometricOperationResult(true, "Autenticación exitosa")
                    )
                }

                override fun onAuthenticationError(
                    errorCode: Int,
                    errString: CharSequence
                ) {
                    super.onAuthenticationError(errorCode, errString)
                    completeBiometricRequest(
                        BiometricOperationResult(false, errString.toString())
                    )
                }

                override fun onAuthenticationFailed() {
                    super.onAuthenticationFailed()
                }
            }
        )

        biometricPrompt.authenticate(promptInfo)
    }

    private fun completeBiometricRequest(result: BiometricOperationResult) {
        val callback = pendingBiometricResult
        pendingBiometricResult = null
        callback?.invoke(Result.success(result))
    }
}
