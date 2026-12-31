package ir.salamlang.host

import android.annotation.TargetApi
import android.view.Choreographer

@TargetApi(16)
internal object Frames : Choreographer.FrameCallback {
    fun start() {
        val screen = Choreographer.getInstance()
        screen.removeFrameCallback(this)
        screen.postFrameCallback(this)
    }

    override fun doFrame(frameTimeNanos: Long) {
        if (Host.nativeFrame(frameTimeNanos / 1000000.0)) Choreographer.getInstance().postFrameCallback(this)
    }
}
