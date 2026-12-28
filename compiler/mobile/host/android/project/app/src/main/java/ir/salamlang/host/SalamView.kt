package ir.salamlang.host

import android.content.Context
import android.os.Build
import android.text.InputType
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.SurfaceView
import android.view.View
import android.view.ViewStructure
import android.view.autofill.AutofillManager
import android.view.accessibility.AccessibilityNodeProvider
import android.view.autofill.AutofillValue
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputConnection

class SalamView(context: Context) : SurfaceView(context) {
    /* The IME config of the focused field while it takes part in Autofill, 0 otherwise. */
    private var fillCfg = 0

    private val access: SalamAccess? = if (Build.VERSION.SDK_INT >= 16) SalamAccess(this) else null

    init {
        isFocusable = true
        isFocusableInTouchMode = true
        if (Build.VERSION.SDK_INT >= 26) importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        access?.attach()
    }

    override fun onDetachedFromWindow() {
        access?.detach()
        super.onDetachedFromWindow()
    }

    override fun getAccessibilityNodeProvider(): AccessibilityNodeProvider? = access

    override fun dispatchHoverEvent(event: MotionEvent): Boolean = access?.hover(event) == true || super.dispatchHoverEvent(event)

    /* Hints for the field with this IME config. A password hint is only given to a type=password field, which the page masks. */
    private fun hints(cfg: Int): Array<String> {
        val masked = (cfg and 15) == 6
        return when ((cfg shr 12) and 15) {
            1 -> arrayOf(View.AUTOFILL_HINT_USERNAME)
            2 -> if (masked) arrayOf(View.AUTOFILL_HINT_PASSWORD) else emptyArray()
            3 -> if (masked) arrayOf("newPassword") else emptyArray()
            4 -> arrayOf("smsOTPCode")
            5 -> arrayOf(View.AUTOFILL_HINT_EMAIL_ADDRESS)
            6 -> arrayOf(View.AUTOFILL_HINT_PHONE)
            7 -> arrayOf(View.AUTOFILL_HINT_NAME)
            8 -> arrayOf(View.AUTOFILL_HINT_CREDIT_CARD_NUMBER)
            9 -> arrayOf(View.AUTOFILL_HINT_CREDIT_CARD_EXPIRATION_DATE)
            10 -> arrayOf(View.AUTOFILL_HINT_CREDIT_CARD_EXPIRATION_MONTH)
            11 -> arrayOf(View.AUTOFILL_HINT_CREDIT_CARD_EXPIRATION_YEAR)
            12 -> arrayOf(View.AUTOFILL_HINT_CREDIT_CARD_SECURITY_CODE)
            13 -> arrayOf(View.AUTOFILL_HINT_POSTAL_CODE)
            14 -> arrayOf(View.AUTOFILL_HINT_POSTAL_ADDRESS)
            else -> emptyArray()
        }
    }

    /* Called on the UI thread when the focused text field changes; cfg is 0 when no text field has focus. */
    fun autofillField(cfg: Int) {
        if (Build.VERSION.SDK_INT < 26) return
        val next = if (cfg != 0 && hints(cfg).isNotEmpty()) cfg else 0
        if (next == fillCfg) return
        val am = context.getSystemService(AutofillManager::class.java)
        if (fillCfg != 0 && am != null) {
            am.notifyViewExited(this)
            am.cancel()
        }
        fillCfg = next
        importantForAutofill = if (next != 0) View.IMPORTANT_FOR_AUTOFILL_YES else View.IMPORTANT_FOR_AUTOFILL_NO
        if (next != 0 && am != null && hasFocus()) am.notifyViewEntered(this)
    }

    override fun getAutofillType(): Int = if (fillCfg != 0) View.AUTOFILL_TYPE_TEXT else View.AUTOFILL_TYPE_NONE

    override fun getAutofillHints(): Array<String>? = if (fillCfg != 0) hints(fillCfg) else null

    override fun getAutofillValue(): AutofillValue? = null

    override fun onProvideAutofillStructure(
        structure: ViewStructure,
        flags: Int,
    ) {
        super.onProvideAutofillStructure(structure, flags)
        if (fillCfg == 0) return
        structure.setClassName("android.widget.EditText")
        structure.setDataIsSensitive(true)
        if (Build.VERSION.SDK_INT >= 28) {
            val masked = (fillCfg and 15) == 6
            structure.setInputType(
                InputType.TYPE_CLASS_TEXT or if (masked) InputType.TYPE_TEXT_VARIATION_PASSWORD else InputType.TYPE_TEXT_VARIATION_NORMAL,
            )
        }
    }

    /* Puts a value from the Autofill service into the focused field, only if it is still the field the service was asked about. */
    override fun autofill(value: AutofillValue) {
        if (fillCfg == 0 || !value.isText || Host.imeCfg != fillCfg || !Host.imeShown) return
        val multi = (fillCfg and 65536) != 0
        val text = value.textValue.toString().filter { it >= ' ' || (multi && it == '\n') }
        if (text.isEmpty() || text.toByteArray(Charsets.UTF_8).size >= 512) return
        Host.nativeReplace(text, fillCfg)
    }

    private fun pen(event: MotionEvent, i: Int): Int {
        return when (event.getToolType(i)) {
            MotionEvent.TOOL_TYPE_STYLUS -> 1
            MotionEvent.TOOL_TYPE_ERASER -> 3
            else -> 0
        }
    }

    private fun send(action: Int, event: MotionEvent, i: Int) {
        val flags = pen(event, i)
        if (flags == 0) {
            Host.nativePointer(action, event.getPointerId(i), event.getX(i), event.getY(i))
            return
        }
        val lean = event.getAxisValue(MotionEvent.AXIS_TILT, i).toDouble()
        val way = event.getAxisValue(MotionEvent.AXIS_ORIENTATION, i).toDouble()
        val r = Math.sin(lean)
        val z = Math.cos(lean)
        val tiltX = Math.toDegrees(Math.atan2(-Math.sin(way) * r, z)).toFloat()
        val tiltY = Math.toDegrees(Math.atan2(Math.cos(way) * r, z)).toFloat()
        val touching = action == 0 || action == 2
        val pressure = if (touching) event.getPressure(i).coerceIn(0f, 1f) else 0f
        Host.nativePen(action, event.getPointerId(i), event.getX(i), event.getY(i), flags, pressure, tiltX, tiltY, 0f)
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        val a = event.actionMasked
        if (a == MotionEvent.ACTION_DOWN && !isFocused) requestFocus()
        when (a) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN -> send(0, event, event.actionIndex)
            MotionEvent.ACTION_UP, MotionEvent.ACTION_POINTER_UP -> send(1, event, event.actionIndex)
            MotionEvent.ACTION_CANCEL -> {
                for (i in 0 until event.pointerCount) {
                    send(1, event, i)
                }
            }
            MotionEvent.ACTION_MOVE -> {
                for (i in 0 until event.pointerCount) {
                    send(2, event, i)
                }
            }
        }
        return true
    }

    override fun onHoverEvent(event: MotionEvent): Boolean {
        if (event.pointerCount < 1 || pen(event, 0) == 0) {
            return super.onHoverEvent(event)
        }
        when (event.actionMasked) {
            MotionEvent.ACTION_HOVER_ENTER -> send(5, event, 0)
            MotionEvent.ACTION_HOVER_MOVE -> send(3, event, 0)
            MotionEvent.ACTION_HOVER_EXIT -> send(4, event, 0)
            else -> return super.onHoverEvent(event)
        }
        return true
    }

    override fun onCheckIsTextEditor(): Boolean = true

    override fun onCreateInputConnection(outAttrs: EditorInfo): InputConnection {
        val cfg = Host.imeCfg
        val kb = cfg and 15
        val enter = (cfg shr 4) and 15
        val caps = (cfg shr 8) and 3
        val fix = (cfg shr 10) and 3
        val content = (cfg shr 12) and 15
        val multi = (cfg and 65536) != 0
        var type = InputType.TYPE_CLASS_TEXT
        when (kb) {
            1 -> type = type or InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS
            2 -> type = type or InputType.TYPE_TEXT_VARIATION_URI
            3 -> type = InputType.TYPE_CLASS_PHONE
            4 -> type = InputType.TYPE_CLASS_NUMBER
            5 -> type = InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_DECIMAL or InputType.TYPE_NUMBER_FLAG_SIGNED
            6 -> type = type or InputType.TYPE_TEXT_VARIATION_PASSWORD
            7 -> type = type or InputType.TYPE_TEXT_VARIATION_WEB_EDIT_TEXT
        }
        if (content == 2 || content == 3) {
            if (kb != 6) type = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
        }
        if ((type and InputType.TYPE_MASK_CLASS) == InputType.TYPE_CLASS_TEXT) {
            when (caps) {
                0 -> if (kb == 0 && fix != 1) type = type or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
                2 -> type = type or InputType.TYPE_TEXT_FLAG_CAP_WORDS
                3 -> type = type or InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS
            }
            if (fix == 1) type = type or InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS
            if (fix == 2 || (fix == 0 && kb == 0)) type = type or InputType.TYPE_TEXT_FLAG_AUTO_CORRECT
            if (multi) type = type or InputType.TYPE_TEXT_FLAG_MULTI_LINE
        }
        outAttrs.inputType = type
        val action = when (enter) {
            2 -> EditorInfo.IME_ACTION_DONE
            3 -> EditorInfo.IME_ACTION_GO
            4 -> EditorInfo.IME_ACTION_NEXT
            5 -> EditorInfo.IME_ACTION_PREVIOUS
            6 -> EditorInfo.IME_ACTION_SEARCH
            7 -> EditorInfo.IME_ACTION_SEND
            else -> EditorInfo.IME_ACTION_UNSPECIFIED
        }
        outAttrs.imeOptions = action or EditorInfo.IME_FLAG_NO_FULLSCREEN or EditorInfo.IME_FLAG_NO_EXTRACT_UI
        if (multi && enter == 0) outAttrs.imeOptions = outAttrs.imeOptions or EditorInfo.IME_FLAG_NO_ENTER_ACTION
        return SalamInput(this)
    }
}

private class SalamInput(view: SalamView) : BaseInputConnection(view, false) {
    override fun commitText(text: CharSequence, newCursorPosition: Int): Boolean {
        Host.nativeCommit(text.toString())
        return true
    }

    override fun setComposingText(text: CharSequence, newCursorPosition: Int): Boolean {
        val s = text.toString()
        Host.nativePreedit(s, if (newCursorPosition > 0) s.toByteArray(Charsets.UTF_8).size else 0)
        return true
    }

    override fun finishComposingText(): Boolean = true

    override fun deleteSurroundingText(beforeLength: Int, afterLength: Int): Boolean {
        repeat(beforeLength) { key(KeyEvent.KEYCODE_DEL) }
        repeat(afterLength) { key(KeyEvent.KEYCODE_FORWARD_DEL) }
        return true
    }

    override fun sendKeyEvent(event: KeyEvent): Boolean {
        Host.nativeKey(if (event.action == KeyEvent.ACTION_DOWN) 1 else 0, event.keyCode, event.metaState)
        val ch = event.unicodeChar
        if (event.action == KeyEvent.ACTION_DOWN && ch > 0) {
            Host.nativeText(String(Character.toChars(ch)))
        }
        return true
    }

    override fun performEditorAction(actionCode: Int): Boolean {
        key(KeyEvent.KEYCODE_ENTER)
        return true
    }

    private fun key(code: Int) {
        Host.nativeKey(1, code, 0)
        Host.nativeKey(0, code, 0)
    }
}
