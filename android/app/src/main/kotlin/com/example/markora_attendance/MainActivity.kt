package com.example.markora_attendance

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.spec.ECGenParameterSpec
import java.util.UUID

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "markora/phone").setMethodCallHandler { call, result ->
            if (call.method !in listOf("lookup", "create")) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                val scope = requireNotNull(call.argument<String>("scope"))
                val prefs = getSharedPreferences("phone_identity", MODE_PRIVATE)
                val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                var id = prefs.getString(scope, null)
                if (id == null || !store.containsAlias("markora.$id")) {
                    if (call.method == "lookup") {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    id = UUID.randomUUID().toString()
                    val spec = KeyGenParameterSpec.Builder("markora.$id", KeyProperties.PURPOSE_SIGN)
                        .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                        .setDigests(KeyProperties.DIGEST_SHA256).build()
                    KeyPairGenerator.getInstance("EC", "AndroidKeyStore").apply {
                        initialize(spec)
                        generateKeyPair()
                    }
                    check(prefs.edit().putString(scope, id).commit())
                }
                val bytes = store.getCertificate("markora.$id").publicKey.encoded
                val pem = Base64.encodeToString(bytes, Base64.NO_WRAP).chunked(64).joinToString("\n")
                result.success(mapOf("id" to id, "label" to android.os.Build.MODEL.take(80),
                    "public_key_pem" to "-----BEGIN PUBLIC KEY-----\n$pem\n-----END PUBLIC KEY-----"))
            } catch (e: Exception) {
                result.error("KEYSTORE", "Could not access the phone identity.", null)
            }
        }
    }
}
