package jp.universityschedule.alarm

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import jp.universityschedule.scope.NativeScopeFence

class MorningAlarmActionActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val capturedIntent = Intent(intent)
        val ownerHash = capturedIntent.getStringExtra(EXTRA_OWNER_HASH)
        val isTest = intent?.getBooleanExtra(EXTRA_IS_TEST, false) ?: false
        val coordinator = MorningAlarmCoordinator(this)
        if (!NativeScopeFence.matchesIntent(this, capturedIntent) ||
            !coordinator.isActiveOwnerHash(ownerHash)) {
            finish()
            return
        }
        val shouldOpenToday = when (intent?.action) {
            ACTION_ALARM_OPEN_TODAY -> true
            ACTION_ALARM_STOP_AND_OPEN -> true
            else -> false
        }
        runCatching {
            coordinator.handleStop(ownerHash, isTest)
            if (shouldOpenToday &&
                NativeScopeFence.matchesIntent(this, capturedIntent) &&
                coordinator.isActiveOwnerHash(ownerHash)
            ) {
                morningAlarmTodayIntent(this, capturedIntent)?.let(::startActivity)
            }
        }
        finish()
    }
}
