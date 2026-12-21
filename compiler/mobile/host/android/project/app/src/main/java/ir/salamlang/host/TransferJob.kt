package ir.salamlang.host

import android.app.job.JobParameters
import android.app.job.JobService

/* Runs one upload of Transfer. The system may start it in a process without the app's screen. */
class TransferJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean = Transfer.startJob(this, params)

    override fun onStopJob(params: JobParameters): Boolean = Transfer.stopJob(params)
}
