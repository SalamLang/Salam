package ir.salamlang.host

import android.annotation.TargetApi
import android.content.Context
import android.graphics.Rect
import android.os.Build
import android.text.InputType
import android.util.SparseArray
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

/* One input of the page, offered to the Autofill service as a virtual view. */
private class FillField(val id: Int, val cfg: Int, val form: Int, val bounds: IntArray, val value: String)

class SalamView(context: Context) : SurfaceView(context) {
    private var fields = LinkedHashMap<Int, FillField>()
    private var focusCfg = 0
    private var entered = View.NO_ID

    /* The form of the last entered field. Only its fields are offered, so a sign-in and a sign-up form on one page stay apart. */
    private var form: Int? = null

    private val access: SalamAccess? = if (Build.VERSION.SDK_INT >= 16) SalamAccess(this) else null

    init {
        isFocusable = true
        isFocusableInTouchMode = true
        if (Build.VERSION.SDK_INT >= 26) importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        access?.attach()
        autofillState()
        autofillFields(Host.autofill)
    }

    override fun onWindowFocusChanged(hasWindowFocus: Boolean) {
        super.onWindowFocusChanged(hasWindowFocus)
        if (hasWindowFocus) autofillState()
    }

    /* The page sends its inputs and their values only while an Autofill service is on. */
    private fun autofillState() {
        if (Build.VERSION.SDK_INT < 26) return
        val on = context.getSystemService(AutofillManager::class.java)?.isEnabled == true
        Host.nativeAutofillOn(on)
        if (!on) {
            Host.autofill = ""
            autofillFields("")
        }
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
        focusCfg = cfg
        if (Build.VERSION.SDK_INT >= 26) enterField()
    }

    /* A new list of the inputs the page offers for Autofill: id, IME config, form, bounds and value per line. */
    fun autofillFields(list: String) {
        if (Build.VERSION.SDK_INT < 26) return
        val next = LinkedHashMap<Int, FillField>()
        for (line in list.split('\n')) {
            val f = line.split('\t')
            if (f.size != 8) continue
            val n = IntArray(7) { f[it].toIntOrNull() ?: 0 }
            if (hints(n[1]).isEmpty()) continue
            next[n[0]] = FillField(n[0], n[1], n[2], intArrayOf(n[3], n[4], n[5], n[6]), AccessItem.unescape(f[7]))
        }
        val old = fields
        fields = next
        importantForAutofill = if (next.isNotEmpty()) View.IMPORTANT_FOR_AUTOFILL_YES else View.IMPORTANT_FOR_AUTOFILL_NO
        val am = context.getSystemService(AutofillManager::class.java) ?: return
        enterField()
        for (field in next.values) {
            val before = old[field.id]
            if (before == null) {
                if (Build.VERSION.SDK_INT >= 27) am.notifyViewVisibilityChanged(this, field.id, true)
            } else if (before.value != field.value && field.form == form) {
                am.notifyValueChanged(this, field.id, AutofillValue.forText(field.value))
            }
        }
        if (Build.VERSION.SDK_INT >= 27) {
            for (id in old.keys) {
                if (!next.containsKey(id)) am.notifyViewVisibilityChanged(this, id, false)
            }
        }
    }

    fun autofillCommit() {
        if (Build.VERSION.SDK_INT >= 26) context.getSystemService(AutofillManager::class.java)?.commit()
    }

    @TargetApi(26)
    private fun enterField() {
        val field = fields.values.firstOrNull { it.cfg == focusCfg }
        val id = field?.id ?: View.NO_ID
        if (id == entered) return
        val am = context.getSystemService(AutofillManager::class.java) ?: return
        if (entered != View.NO_ID) am.notifyViewExited(this, entered)
        entered = View.NO_ID
        if (field == null || !hasFocus()) return
        if (form != null && form != field.form) am.cancel()
        form = field.form
        val at = IntArray(2)
        getLocationOnScreen(at)
        val box = Rect(at[0] + field.bounds[0], at[1] + field.bounds[1], 0, 0)
        box.right = box.left + field.bounds[2]
        box.bottom = box.top + field.bounds[3]
        am.notifyViewEntered(this, id, box)
        entered = id
    }

    @TargetApi(26)
    override fun onProvideAutofillVirtualStructure(
        structure: ViewStructure,
        flags: Int,
    ) {
        super.onProvideAutofillVirtualStructure(structure, flags)
        val offered = fields.values.filter { it.form == (form ?: fields.values.first().form) }
        if (offered.isEmpty()) return
        val parent = structure.autofillId ?: return
        var index = structure.addChildCount(offered.size)
        for (field in offered) {
            val child = structure.newChild(index++)
            child.setAutofillId(parent, field.id)
            child.setId(field.id, null, null, null)
            child.setClassName("android.widget.EditText")
            child.setAutofillType(View.AUTOFILL_TYPE_TEXT)
            child.setAutofillHints(hints(field.cfg))
            child.setAutofillValue(AutofillValue.forText(field.value))
            child.setDimens(field.bounds[0], field.bounds[1], 0, 0, field.bounds[2], field.bounds[3])
            child.setVisibility(View.VISIBLE)
            child.setDataIsSensitive(true)
            if (Build.VERSION.SDK_INT >= 28) {
                val masked = (field.cfg and 15) == 6
                child.setInputType(
                    InputType.TYPE_CLASS_TEXT or if (masked) InputType.TYPE_TEXT_VARIATION_PASSWORD else InputType.TYPE_TEXT_VARIATION_NORMAL,
                )
            }
        }
    }

    /* Puts the values of one Autofill dataset into their inputs. The page rejects a value whose input has changed. */
    @TargetApi(26)
    override fun autofill(values: SparseArray<AutofillValue>) {
        for (i in 0 until values.size()) {
            val field = fields[values.keyAt(i)] ?: continue
            val value = values.valueAt(i)
            if (!value.isText) continue
            val multi = (field.cfg and 65536) != 0
            val text = value.textValue.toString().filter { it >= ' ' || (multi && it == '\n') }
            if (text.isEmpty() || text.toByteArray(Charsets.UTF_8).size >= 512) continue
            Host.nativeReplace(text, field.cfg)
        }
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
            Host.nativePointer(action, event.getPointerId(i), event.getX(i), event.getY(i), event.eventTime.toDouble())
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
