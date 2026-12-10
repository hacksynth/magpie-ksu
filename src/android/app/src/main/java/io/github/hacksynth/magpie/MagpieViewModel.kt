package io.github.hacksynth.magpie

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

enum class Env { CHECKING, NO_ROOT, NO_MODULE, READY }

data class Info(
    val running: Boolean = false,
    val pid: String = "",
    val autostart: Boolean = false,
    val addr: String = "127.0.0.1:3425",
    val webEnable: Boolean = true,
    val webAddr: String = "127.0.0.1:3430",
    val url: String = "",
    val magpieVersion: String = "",
    val moduleVersion: String = "",
)

data class UiState(
    val env: Env = Env.CHECKING,
    val info: Info = Info(),
    val busy: Boolean = false,
    val message: String? = null,
    val log: String = "",
    val logName: String = "serve",
)

class MagpieViewModel : ViewModel() {
    private val _state = MutableStateFlow(UiState())
    val state: StateFlow<UiState> = _state.asStateFlow()

    init {
        refresh()
        viewModelScope.launch {
            while (true) {
                delay(5000)
                if (_state.value.env == Env.READY && !_state.value.busy) loadInfo()
            }
        }
    }

    fun refresh() = viewModelScope.launch {
        val id = RootShell.exec("id -u")
        if (!id.ok || id.out.trim() != "0") {
            _state.update { it.copy(env = Env.NO_ROOT) }
            return@launch
        }
        val has = RootShell.exec("test -x ${RootShell.CTL}")
        if (!has.ok) {
            _state.update { it.copy(env = Env.NO_MODULE) }
            return@launch
        }
        _state.update { it.copy(env = Env.READY) }
        loadInfo()
    }

    private suspend fun loadInfo() {
        val r = RootShell.ctl("info")
        if (!r.ok) return
        val m = r.out.lines().mapNotNull { line ->
            val i = line.indexOf('=')
            if (i > 0) line.substring(0, i) to line.substring(i + 1) else null
        }.toMap()
        _state.update {
            it.copy(
                info = Info(
                    running = m["status"] == "running",
                    pid = m["pid"].orEmpty(),
                    autostart = m["autostart"] == "on",
                    addr = m["addr"].orEmpty(),
                    webEnable = m["web_enable"] == "1",
                    webAddr = m["web_addr"].orEmpty(),
                    url = m["url"].orEmpty(),
                    magpieVersion = m["magpie_version"].orEmpty(),
                    moduleVersion = m["module_version"].orEmpty(),
                )
            )
        }
    }

    private fun action(args: String, done: String? = null) = viewModelScope.launch {
        _state.update { it.copy(busy = true) }
        val r = RootShell.ctl(args)
        loadInfo()
        _state.update { it.copy(busy = false, message = if (r.ok) (done ?: r.text) else r.text.ifEmpty { "操作失败（$args）" }) }
    }

    fun start() = action("service start")
    fun stop() = action("service stop")
    fun restart() = action("service restart")
    fun setAutostart(on: Boolean) = action("autostart ${if (on) "on" else "off"}")

    fun saveConfig(addr: String, webEnable: Boolean, webAddr: String) = viewModelScope.launch {
        _state.update { it.copy(busy = true) }
        val cmd = listOf(
            "config set MAGPIE_ADDR ${RootShell.quote(addr)}",
            "config set WEB_ENABLE ${if (webEnable) 1 else 0}",
            "config set WEB_ADDR ${RootShell.quote(webAddr)}",
        ).joinToString(" && ") { "${RootShell.CTL} $it" }
        val r = RootShell.exec(cmd)
        val restart = if (r.ok && _state.value.info.running) RootShell.ctl("service restart") else null
        loadInfo()
        val msg = when {
            !r.ok -> r.text.ifEmpty { "保存失败" }
            restart != null && !restart.ok -> "已保存，但重启失败：${restart.text}"
            restart != null -> "已保存并重启服务"
            else -> "已保存，下次启动生效"
        }
        _state.update { it.copy(busy = false, message = msg) }
    }

    fun loadLog(name: String = _state.value.logName) = viewModelScope.launch {
        val r = RootShell.ctl("log 300 $name")
        _state.update { it.copy(log = r.text.ifEmpty { "（暂无日志）" }, logName = name) }
    }

    fun consumeMessage() = _state.update { it.copy(message = null) }
}
