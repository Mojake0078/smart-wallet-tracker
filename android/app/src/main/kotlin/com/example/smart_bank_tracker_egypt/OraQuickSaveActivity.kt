package com.example.smart_bank_tracker_egypt

import android.content.Context
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.AdapterView
import android.widget.ArrayAdapter
import android.widget.EditText
import android.widget.Spinner
import android.widget.TextView
import android.widget.Toast
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.fragment.app.FragmentActivity
import org.json.JSONObject
import java.time.LocalDateTime
import java.util.UUID

/**
 * ورقة الإضافة السريعة اللي بتفتح من الودجت.
 *
 * دي مش شاشة التطبيق: نافذة صغيرة فوق الشاشة الرئيسية، بتاخد مبلغ وحساب
 * (اختياري)، وبتأكد إن اللي بيضغط إنت قبل ما تتسجل — لو المستخدم سايب
 * الإعداد مفعّل. بعد كده الإدخال بيتكتب في الطابور، والتطبيق بيسجّله أول ما
 * يفتح. الورقة ما بتمنعش فتح التطبيق في أي حالة: لو مفيش تأكيد على الجهاز
 * خالص، الإدخال بيتحفظ وبيقول للمستخدم إنه اتحفظ من غير تأكيد.
 */
class OraQuickSaveActivity : FragmentActivity() {

    companion object {
        const val EXTRA_TYPE = "surface_quick_save_type"
        const val TYPE_EXPENSE = "debit"
        const val TYPE_INCOME = "credit"
    }

    private lateinit var amountInput: EditText
    private lateinit var noteInput: EditText
    private lateinit var accountSpinner: Spinner
    private lateinit var errorText: TextView

    private var type: String = TYPE_EXPENSE
    private var accounts: List<OraSurfaceFiles.Snapshot.Account> = emptyList()
    private var selectedAccountId: Int? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        type = intent.getStringExtra(EXTRA_TYPE) ?: TYPE_EXPENSE
        setContentView(R.layout.surface_quick_save)

        amountInput = findViewById(R.id.surface_save_amount)
        noteInput = findViewById(R.id.surface_save_note)
        accountSpinner = findViewById(R.id.surface_save_account)
        errorText = findViewById(R.id.surface_save_error)

        val isIncome = type == TYPE_INCOME
        findViewById<TextView>(R.id.surface_save_title).setText(
            if (isIncome) R.string.surface_quick_income else R.string.surface_quick_expense,
        )
        amountInput.hint = getString(R.string.surface_save_amount_hint)
        noteInput.hint = getString(R.string.surface_save_note_hint)
        amountInput.requestFocus()

        accounts = OraSurfaceFiles.readSnapshot(this)?.accounts ?: emptyList()
        bindAccounts()

        findViewById<View>(R.id.surface_save_confirm).setOnClickListener { onSave() }
        findViewById<View>(R.id.surface_save_cancel).setOnClickListener { finish() }
    }

    private fun bindAccounts() {
        val labels = ArrayList<String>()
        labels.add(getString(R.string.surface_save_no_account))
        for (account in accounts) labels.add(account.label)
        val adapter = ArrayAdapter(this, android.R.layout.simple_spinner_item, labels)
        adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item)
        accountSpinner.adapter = adapter
        accountSpinner.onItemSelectedListener = object : AdapterView.OnItemSelectedListener {
            override fun onItemSelected(parent: AdapterView<*>?, view: View?, position: Int, id: Long) {
                selectedAccountId = if (position == 0) null else accounts.getOrNull(position - 1)?.id
            }

            override fun onNothingSelected(parent: AdapterView<*>?) {
                selectedAccountId = null
            }
        }
        // الحساب الأول في القايمة هو «من غير حساب»: الإدخال بيتسجل ويظهر في
        // «معاملات من غير حساب» بدل ما نتخمّن حساب مش بتاعه.
        selectedAccountId = null
    }

    private fun onSave() {
        errorText.visibility = View.GONE
        val amount = parseAmount(amountInput.text.toString())
        if (amount == null || amount <= 0.0) {
            showError(getString(R.string.surface_save_bad_amount))
            return
        }
        val confirmWanted = OraSurfaceFiles.confirmBeforeSave(this)
        if (!confirmWanted) {
            save(amount, confirmed = false)
            return
        }
        if (!canConfirm()) {
            // مفيش بصمة ولا رقم سر على الجهاز: السؤال مستحيل، والإدخال
            // بيتحفظ مع سبب مكتوب بدل ما يقف.
            save(amount, confirmed = false, unconfirmedReason = getString(R.string.surface_save_no_lock))
            return
        }
        confirmThenSave(amount)
    }

    /**
     * هل الجهاز يقدر يسأل «إنت إنت؟» — بصمة أو رقم سر/نمط. لو لأ، السؤال
     * مستحيل، والإدخال بيتحفظ مع سبب مكتوب بدل ما يقف.
     */
    private fun canConfirm(): Boolean = try {
        BiometricManager.from(this).canAuthenticate(authenticators()) ==
            BiometricManager.BIOMETRIC_SUCCESS
    } catch (_: Exception) {
        false
    }

    private fun authenticators(): Int =
        BiometricManager.Authenticators.BIOMETRIC_WEAK or
            BiometricManager.Authenticators.DEVICE_CREDENTIAL

    private fun confirmThenSave(amount: Double) {
        val executor = mainExecutor
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                save(amount, confirmed = true)
            }

            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                showError(getString(R.string.surface_save_not_confirmed))
            }

            override fun onAuthenticationFailed() {
                // محاولة فاشلة: النافذة بتفضل مفتوحة والمستخدم بيجرّب تاني.
            }
        }
        val prompt = BiometricPrompt(this, executor, callback)
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle(getString(R.string.surface_save_confirm_title))
            .setSubtitle(getString(R.string.surface_save_confirm_subtitle))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            info.setAllowedAuthenticators(authenticators())
        } else {
            @Suppress("DEPRECATION")
            info.setDeviceCredentialAllowed(true)
        }
        try {
            prompt.authenticate(info.build())
        } catch (_: Exception) {
            showError(getString(R.string.surface_save_not_confirmed))
        }
    }

    private fun save(amount: Double, confirmed: Boolean, unconfirmedReason: String? = null) {
        val entry = JSONObject()
            .put("id", UUID.randomUUID().toString())
            .put("type", type)
            .put("amount", amount)
            .put("account_id", selectedAccountId ?: JSONObject.NULL)
            .put("note", noteInput.text.toString().trim())
            // وقت محلي زي باقي المعاملات في التطبيق، عشان الشهر واليوم
            // يتحسبوا بتوقيت المستخدم مش بتوقيت جرينتش.
            .put("created_at", LocalDateTime.now().toString())
        if (!OraSurfaceFiles.appendPending(this, entry)) {
            showError(getString(R.string.surface_save_failed))
            return
        }
        OraSurfaceWidgets.refresh(this)
        val message = when {
            !confirmed && unconfirmedReason != null -> unconfirmedReason
            else -> getString(R.string.surface_save_ok)
        }
        Toast.makeText(this, message, Toast.LENGTH_LONG).show()
        setResult(RESULT_OK)
        finish()
    }

    private fun showError(message: String) {
        errorText.text = message
        errorText.visibility = View.VISIBLE
    }

    /**
     * بيقرا المبلغ من نص المستخدم: أرقام عربية أو لاتينية، وبفاصلة أو نقطة
     * عشرية. أي حاجة تانية بترجع null.
     */
    private fun parseAmount(raw: String): Double? {
        val normalized = StringBuilder()
        for (char in raw.trim()) {
            when {
                char in '٠'..'٩' -> normalized.append('0' + (char - '٠'))
                char in '۰'..'۹' -> normalized.append('0' + (char - '۰'))
                char in '0'..'9' -> normalized.append(char)
                char == '.' || char == '٫' -> normalized.append('.')
                char == ',' || char == '٬' -> Unit
                char.isWhitespace() -> Unit
                else -> return null
            }
        }
        val text = normalized.toString()
        if (text.isEmpty()) return null
        return text.toDoubleOrNull()
    }
}
