package ir.abrova.push.flutter

/**
 * Events that arrive while no Dart side listens (app closed, process alive).
 * Messages are all kept, up to [limit]. Of a state, such as the connection, only the last one matters.
 */
internal class PendingEvents(private val limit: Int = 100) {
    private val events = mutableListOf<Pair<String, Any?>>()

    @Synchronized
    fun add(method: String, arguments: Any?) {
        if (method !in KEEP_ALL) events.removeAll { it.first == method }
        events.add(Pair(method, arguments))
        if (events.size > limit) events.removeAt(0)
    }

    /** Everything waiting, oldest first. Each event is returned once. */
    @Synchronized
    fun takeAll(): List<Pair<String, Any?>> = events.toList().also { events.clear() }

    private companion object {
        val KEEP_ALL = setOf(
            "onMessage", "onNotificationTapped", "onNotificationAction",
            "onInboxMessageReceived", "onInboxMessageStatusChanged"
        )
    }
}
