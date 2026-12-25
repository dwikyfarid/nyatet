package com.nyatet.nyatet

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Menerima hasil login Google dari browser (com.nyatet.nyatet://masuk), lalu
 * mengembalikan pengguna ke [MainActivity]. Dipisah dari MainActivity supaya
 * Custom Tab di atasnya ikut tertutup dan tidak ada MainActivity kedua.
 *
 * Verifier saja tidak cukup untuk masuk: Dart harus menukarnya bersama cookie
 * tantangan dari login yang dimulai di HP ini.
 */
class SignInReturnActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        intent?.data?.getQueryParameter(VERIFIER_PARAM)
            ?.takeIf { it.isNotEmpty() }
            ?.let { verifier = it }
        startActivity(
            Intent(this, MainActivity::class.java).addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            ),
        )
        finish()
    }

    companion object {
        private const val VERIFIER_PARAM = "neon_auth_session_verifier"
        private var verifier: String? = null

        /** Sekali ambil; hanya dipanggil di main thread. */
        fun takeVerifier(): String? = verifier.also { verifier = null }
    }
}
