package ir.salamlang.host

import android.content.Context
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.view.MotionEvent
import android.view.View
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityManager
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityNodeProvider

/* One node of the page, as std/gui/ui/access.salam writes it. */
class AccessItem(
    val id: Int,
    val parent: Int,
    val role: String,
    val level: Int,
    val checked: Int,
    val expanded: Int,
    val flags: Int,
    val live: Int,
    val bounds: IntArray,
    val name: String,
    val value: String,
    val hint: String,
) {
    fun has(bit: Int): Boolean = (flags and bit) != 0

    val label: String get() = listOf(name, value).filter { it.isNotEmpty() }.joinToString(", ")

    companion object {
        const val FOCUSABLE = 1
        const val FOCUSED = 2
        const val DISABLED = 4
        const val SELECTED = 8
        const val REQUIRED = 16
        const val INVALID = 32
        const val PASSWORD = 64
        const val EDITABLE = 128
        const val MULTILINE = 256
        const val CLICKABLE = 512

        private fun unescape(s: String): String {
            if (s.indexOf('\\') < 0) return s
            val out = StringBuilder()
            var i = 0
            while (i < s.length) {
                var c = s[i]
                if (c == '\\' && i + 1 < s.length) {
                    i++
                    c = when (s[i]) {
                        'n' -> '\n'
                        't' -> '\t'
                        else -> s[i]
                    }
                }
                out.append(c)
                i++
            }
            return out.toString()
        }

        fun parse(tree: String): List<AccessItem> {
            val out = ArrayList<AccessItem>()
            for (line in tree.split('\n')) {
                val f = line.split('\t')
                if (f.size != 15) continue
                val n = IntArray(12)
                var ok = true
                for (i in intArrayOf(0, 1, 3, 4, 5, 6, 7, 8, 9, 10, 11)) {
                    n[i] = f[i].toIntOrNull() ?: run {
                        ok = false
                        0
                    }
                }
                if (!ok) continue
                out.add(
                    AccessItem(
                        n[0], n[1], f[2], n[3], n[4], n[5], n[6], n[7],
                        intArrayOf(n[8], n[9], n[10], n[11]),
                        unescape(f[12]), unescape(f[13]), unescape(f[14]),
                    ),
                )
            }
            return out
        }
    }
}

object Access {
    const val REVEAL = 0
    const val FOCUS = 1
    const val CLICK = 2
    const val SET = 3
    const val INCREASE = 4
    const val DECREASE = 5

    @Volatile
    var provider: SalamAccess? = null

    @JvmStatic external fun nativeOn(on: Boolean)

    @JvmStatic external fun nativeAction(id: Int, code: Int, text: String)

    /* Called on the app thread with a new snapshot of the page. */
    @JvmStatic
    fun update(tree: String) {
        val p = provider ?: return
        val items = AccessItem.parse(tree)
        p.view.post { p.update(items) }
    }
}

/* Gives TalkBack one virtual view for every node of the page drawn in the SalamView. */
class SalamAccess(val view: View) : AccessibilityNodeProvider() {
    private var items = LinkedHashMap<Int, AccessItem>()
    private var rootId = 0
    private var accessFocus = View.NO_ID
    private var hovered = View.NO_ID
    private val manager = view.context.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
    private val listener = AccessibilityManager.AccessibilityStateChangeListener { on -> Access.nativeOn(on) }

    fun attach() {
        Access.provider = this
        manager?.addAccessibilityStateChangeListener(listener)
        Access.nativeOn(manager?.isEnabled == true)
    }

    fun detach() {
        manager?.removeAccessibilityStateChangeListener(listener)
        if (Access.provider === this) Access.provider = null
    }

    fun update(list: List<AccessItem>) {
        val old = items
        val next = LinkedHashMap<Int, AccessItem>()
        for (item in list) next[item.id] = item
        items = next
        rootId = list.firstOrNull { it.parent < 0 }?.id ?: 0
        if (accessFocus != View.NO_ID && !next.containsKey(accessFocus)) accessFocus = View.NO_ID
        if (hovered != View.NO_ID && !next.containsKey(hovered)) hovered = View.NO_ID
        send(View.NO_ID, AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED)
        for (item in list) {
            val before = old[item.id]
            if (item.live > 0 && (before == null || before.label != item.label)) {
                send(item.id, AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED)
            }
            if (item.has(AccessItem.FOCUSED) && before?.has(AccessItem.FOCUSED) != true) {
                send(item.id, AccessibilityEvent.TYPE_VIEW_FOCUSED)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun send(id: Int, type: Int) {
        if (manager?.isEnabled != true) return
        val parent = view.parent ?: return
        val event = AccessibilityEvent.obtain(type)
        if (id == View.NO_ID) {
            view.onInitializeAccessibilityEvent(event)
        } else {
            val item = items[id] ?: return
            event.packageName = view.context.packageName
            event.className = className(item)
            event.setSource(view, id)
            event.isEnabled = !item.has(AccessItem.DISABLED)
            event.text.add(item.label)
        }
        parent.requestSendAccessibilityEvent(view, event)
    }

    private fun className(item: AccessItem): String = when (item.role) {
        "button" -> "android.widget.Button"
        "textbox", "searchbox" -> "android.widget.EditText"
        "checkbox" -> "android.widget.CheckBox"
        "radio" -> "android.widget.RadioButton"
        "switch" -> "android.widget.Switch"
        "slider" -> "android.widget.SeekBar"
        "combobox" -> "android.widget.Spinner"
        "image" -> "android.widget.ImageView"
        "progressbar", "meter" -> "android.widget.ProgressBar"
        "text", "heading", "link" -> "android.widget.TextView"
        "dialog", "alertdialog" -> "android.app.Dialog"
        else -> "android.view.View"
    }

    @Suppress("DEPRECATION")
    override fun createAccessibilityNodeInfo(virtualViewId: Int): AccessibilityNodeInfo? {
        if (virtualViewId == View.NO_ID) {
            val host = AccessibilityNodeInfo.obtain(view)
            view.onInitializeAccessibilityNodeInfo(host)
            for (item in items.values) {
                if (item.parent == rootId && item.id != rootId) host.addChild(view, item.id)
            }
            return host
        }
        val item = items[virtualViewId] ?: return null
        val info = AccessibilityNodeInfo.obtain(view, virtualViewId)
        info.packageName = view.context.packageName
        info.className = className(item)
        if (item.parent == rootId) info.setParent(view) else info.setParent(view, item.parent)
        for (child in items.values) {
            if (child.parent == item.id) info.addChild(view, child.id)
        }
        val at = IntArray(2)
        view.getLocationOnScreen(at)
        val box = Rect(item.bounds[0], item.bounds[1], item.bounds[0] + item.bounds[2], item.bounds[1] + item.bounds[3])
        val outer = items[item.parent]?.takeIf { it.id != rootId }?.bounds
        info.setBoundsInParent(Rect(box).apply { if (outer != null) offset(-outer[0], -outer[1]) })
        info.setBoundsInScreen(Rect(box).apply { offset(at[0], at[1]) })
        info.isVisibleToUser = view.isShown
        info.isEnabled = !item.has(AccessItem.DISABLED)
        info.isFocusable = item.has(AccessItem.FOCUSABLE)
        info.isFocused = item.has(AccessItem.FOCUSED)
        info.isSelected = item.has(AccessItem.SELECTED)
        info.isPassword = item.has(AccessItem.PASSWORD)
        info.isCheckable = item.checked >= 0
        info.isChecked = item.checked == 1
        info.isContentInvalid = item.has(AccessItem.INVALID)
        info.liveRegion = item.live

        val editable = item.has(AccessItem.EDITABLE)
        if (item.role == "textbox") {
            info.isEditable = editable
            info.isMultiLine = item.has(AccessItem.MULTILINE)
            info.text = item.value
            if (Build.VERSION.SDK_INT >= 26) info.hintText = item.name else info.contentDescription = item.label
        } else if (item.role == "text" || item.role == "heading") {
            info.text = item.name
        } else if (item.label.isNotEmpty()) {
            info.contentDescription = item.label
        }
        if (Build.VERSION.SDK_INT >= 28) {
            info.isHeading = item.role == "heading"
            info.isScreenReaderFocusable = item.label.isNotEmpty() || item.has(AccessItem.CLICKABLE)
            if (item.hint.isNotEmpty()) info.tooltipText = item.hint
            if (item.role == "dialog") info.paneTitle = item.name
        }

        if (accessFocus == virtualViewId) {
            info.isAccessibilityFocused = true
            info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_CLEAR_ACCESSIBILITY_FOCUS)
        } else {
            info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_ACCESSIBILITY_FOCUS)
        }
        if (Build.VERSION.SDK_INT >= 23) info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_SHOW_ON_SCREEN)
        if (item.has(AccessItem.DISABLED)) return info
        if (item.has(AccessItem.FOCUSABLE) && !item.has(AccessItem.FOCUSED)) {
            info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_FOCUS)
        }
        if (item.has(AccessItem.CLICKABLE) || editable) {
            info.isClickable = true
            info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_CLICK)
        }
        if (item.expanded == 0) info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_EXPAND)
        if (item.expanded == 1) info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_COLLAPSE)
        if (editable) info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_SET_TEXT)
        if (item.role == "slider") {
            info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_FORWARD)
            info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_BACKWARD)
        }
        return info
    }

    override fun performAction(virtualViewId: Int, action: Int, arguments: Bundle?): Boolean {
        if (virtualViewId == View.NO_ID) return view.performAccessibilityAction(action, arguments)
        if (!items.containsKey(virtualViewId)) return false
        when (action) {
            AccessibilityNodeInfo.ACTION_ACCESSIBILITY_FOCUS -> {
                if (accessFocus == virtualViewId) return false
                accessFocus = virtualViewId
                view.invalidate()
                send(virtualViewId, AccessibilityEvent.TYPE_VIEW_ACCESSIBILITY_FOCUSED)
                Access.nativeAction(virtualViewId, Access.REVEAL, "")
                return true
            }
            AccessibilityNodeInfo.ACTION_CLEAR_ACCESSIBILITY_FOCUS -> {
                if (accessFocus != virtualViewId) return false
                accessFocus = View.NO_ID
                view.invalidate()
                send(virtualViewId, AccessibilityEvent.TYPE_VIEW_ACCESSIBILITY_FOCUS_CLEARED)
                return true
            }
        }
        val code = when (action) {
            AccessibilityNodeInfo.ACTION_CLICK,
            AccessibilityNodeInfo.ACTION_EXPAND,
            AccessibilityNodeInfo.ACTION_COLLAPSE,
            -> Access.CLICK
            AccessibilityNodeInfo.ACTION_FOCUS -> Access.FOCUS
            AccessibilityNodeInfo.ACTION_SET_TEXT -> Access.SET
            AccessibilityNodeInfo.ACTION_SCROLL_FORWARD -> Access.INCREASE
            AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD -> Access.DECREASE
            android.R.id.accessibilityActionShowOnScreen -> Access.REVEAL
            else -> return false
        }
        val text = arguments?.getCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE)
        Access.nativeAction(virtualViewId, code, text?.toString() ?: "")
        if (action == AccessibilityNodeInfo.ACTION_CLICK) send(virtualViewId, AccessibilityEvent.TYPE_VIEW_CLICKED)
        return true
    }

    override fun findFocus(focus: Int): AccessibilityNodeInfo? {
        val id = if (focus == AccessibilityNodeInfo.FOCUS_ACCESSIBILITY) {
            accessFocus
        } else {
            items.values.firstOrNull { it.has(AccessItem.FOCUSED) }?.id ?: View.NO_ID
        }
        return if (id == View.NO_ID) null else createAccessibilityNodeInfo(id)
    }

    /* Explore by touch: tell TalkBack which node is under the finger. */
    fun hover(event: MotionEvent): Boolean {
        if (manager?.isTouchExplorationEnabled != true) return false
        if (event.getToolType(0) != MotionEvent.TOOL_TYPE_FINGER && event.getToolType(0) != MotionEvent.TOOL_TYPE_UNKNOWN) {
            return false
        }
        val x = event.x.toInt()
        val y = event.y.toInt()
        val id = if (event.actionMasked == MotionEvent.ACTION_HOVER_EXIT) {
            View.NO_ID
        } else {
            items.values.lastOrNull {
                it.id != rootId &&
                    x >= it.bounds[0] && y >= it.bounds[1] &&
                    x < it.bounds[0] + it.bounds[2] && y < it.bounds[1] + it.bounds[3]
            }?.id ?: View.NO_ID
        }
        if (id != hovered) {
            if (id != View.NO_ID) send(id, AccessibilityEvent.TYPE_VIEW_HOVER_ENTER)
            if (hovered != View.NO_ID) send(hovered, AccessibilityEvent.TYPE_VIEW_HOVER_EXIT)
            hovered = id
        }
        return true
    }
}
