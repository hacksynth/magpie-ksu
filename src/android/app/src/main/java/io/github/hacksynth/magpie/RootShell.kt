package io.github.hacksynth.magpie

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlin.concurrent.thread

/** 通过 su 执行命令；所有模块操作都经由 magpiectl，App 不直接管理进程。 */
object RootShell {
    const val MODULE_DIR = "/data/adb/modules/magpie"
    const val CTL = "$MODULE_DIR/magpiectl"

    data class Result(val code: Int, val out: String, val err: String) {
        val ok get() = code == 0
        val text get() = (out + err).trim()
    }

    suspend fun exec(cmd: String): Result = withContext(Dispatchers.IO) {
        try {
            val p = ProcessBuilder("su", "-c", cmd).start()
            p.outputStream.close()
            var err = ""
            val errReader = thread { err = p.errorStream.bufferedReader().readText() }
            val out = p.inputStream.bufferedReader().readText()
            val code = p.waitFor()
            errReader.join()
            Result(code, out, err)
        } catch (e: Exception) {
            Result(-1, "", e.message ?: e.toString())
        }
    }

    suspend fun ctl(args: String): Result = exec("$CTL $args")

    /** 单引号转义，用于把用户输入安全地拼进 shell 参数。 */
    fun quote(s: String) = "'" + s.replace("'", "'\\''") + "'"
}
