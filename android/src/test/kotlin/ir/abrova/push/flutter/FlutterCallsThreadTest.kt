package ir.abrova.push.flutter

import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

/** Flutter takes channel calls on the main thread only; native callbacks come from other threads. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class FlutterCallsThreadTest {

    /** Records which thread each channel call is made on. */
    private class RecordingMessenger : BinaryMessenger {
        val threads = mutableListOf<Thread>()
        override fun send(channel: String, message: ByteBuffer?) {
            threads.add(Thread.currentThread())
        }
        override fun send(channel: String, message: ByteBuffer?, callback: BinaryMessenger.BinaryReply?) {
            threads.add(Thread.currentThread())
        }
        override fun setMessageHandler(channel: String, handler: BinaryMessenger.BinaryMessageHandler?) {}
    }

    private val messenger = RecordingMessenger()
    private val plugin = AbrovaPushPlugin().apply {
        channel = MethodChannel(messenger, "ir.abrova.push/main")
    }

    @After
    fun tearDown() {
        AbrovaPushPlugin.instance = null
    }

    @Test
    fun `an event from a background thread reaches Flutter on the main thread`() {
        AbrovaPushPlugin.instance = plugin
        for (method in listOf("onNetworkState", "onConnectionState", "onReconnecting", "onError")) {
            val worker = Thread({ plugin.invokeFlutterMethod(method, mapOf("isAvailable" to true)) }, "ConnectivityThread")
            worker.start()
            worker.join()
        }
        shadowOf(Looper.getMainLooper()).idle()

        assertEquals(4, messenger.threads.size)
        assertTrue(messenger.threads.all { it == Looper.getMainLooper().thread })
    }

    @Test
    fun `an event on the main thread is sent at once`() {
        AbrovaPushPlugin.instance = plugin
        plugin.invokeFlutterMethod("onAppState", mapOf("isInForeground" to true))

        assertEquals(listOf(Looper.getMainLooper().thread), messenger.threads)
    }
}
