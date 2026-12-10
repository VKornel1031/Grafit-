package hu.grafit.notifications

import android.app.job.JobParameters
import android.app.job.JobService
import android.os.Handler
import android.os.Looper
import hu.grafit.data.ApiFailure
import java.util.concurrent.Executors
import java.util.concurrent.Future

/** Each Android job owns its completion/cancellation; an immediate check cannot orphan a periodic job. */
abstract class BackgroundNotificationJobService : JobService() {
    private class Run(val parameters: JobParameters) { var future: Future<*>? = null }
    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val running = mutableMapOf<Int, Run>()
    protected abstract fun allowed(): Boolean
    protected abstract fun synchronize()

    override fun onStartJob(params: JobParameters): Boolean {
        if (!allowed()) return false
        val run = Run(params)
        running.remove(params.jobId)?.future?.cancel(true)
        running[params.jobId] = run
        run.future = executor.submit {
            var retry = false
            try {
                BackgroundNotificationStatus.attempt(this)
                synchronize()
                if (!Thread.currentThread().isInterrupted) BackgroundNotificationStatus.success(this)
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
                retry = true
            } catch (e: Exception) {
                retry = e !is ApiFailure || !e.authenticationRequired
                BackgroundNotificationStatus.failure(this, if (e is ApiFailure && e.authenticationRequired)
                    "A KRÉTA-munkamenet lejárt. Jelentkezz be újra." else "Az ellenőrzés nem sikerült. A következő háttérpróba újra megkísérli.")
            } finally {
                main.post {
                    if (running[params.jobId] === run) {
                        running.remove(params.jobId)
                        jobFinished(params, retry && allowed())
                    }
                }
            }
        }
        return true
    }
    override fun onStopJob(params: JobParameters): Boolean {
        running.remove(params.jobId)?.future?.cancel(true)
        return allowed()
    }
    override fun onDestroy() {
        running.values.forEach { it.future?.cancel(true) }
        running.clear()
        executor.shutdownNow()
        super.onDestroy()
    }
}
