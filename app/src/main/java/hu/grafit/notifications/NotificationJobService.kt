package hu.grafit.notifications

class NotificationJobService : BackgroundNotificationJobService() {
    override fun allowed(): Boolean {
        val api = SchoolServices.api(this)
        val calendar = api.profileKey?.let { hu.grafit.data.StudyStore(this).read(it).calendarSync } == true &&
            hu.grafit.integrations.GoogleCalendarSync.permitted(this)
        val options = SchoolNotifications.options(this)
        return api.signedIn && (calendar || options.enabled && options.categories.isNotEmpty() && SchoolNotifications.canNotify(this))
    }
    override fun synchronize() {
        SchoolServices.api(this).checkNotificationUpdates(hu.grafit.data.SchoolEventKind.Message in SchoolNotifications.options(this).categories && SchoolNotifications.options(this).enabled)
        if (Thread.currentThread().isInterrupted) throw InterruptedException()
        hu.grafit.widgets.GrafitWidget.updateAll(this)
        hu.grafit.integrations.GoogleCalendarSync.syncSaved(this)
        LessonLiveNotification.update(this)
    }
}
