package io.github.hacksynth.magpie

import android.annotation.SuppressLint
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Dashboard
import androidx.compose.material.icons.filled.Language
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Terminal
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.viewmodel.compose.viewModel

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        setContent { MagpieTheme { App() } }
    }
}

@Composable
fun MagpieTheme(content: @Composable () -> Unit) {
    val dark = isSystemInDarkTheme()
    val ctx = LocalContext.current
    val scheme = when {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> if (dark) dynamicDarkColorScheme(ctx) else dynamicLightColorScheme(ctx)
        dark -> darkColorScheme()
        else -> lightColorScheme()
    }
    MaterialTheme(colorScheme = scheme, content = content)
}

private enum class Tab(val label: String, val icon: ImageVector) {
    HOME("仪表盘", Icons.Filled.Dashboard),
    WEB("Web UI", Icons.Filled.Language),
    LOG("日志", Icons.Filled.Terminal),
    SETTINGS("设置", Icons.Filled.Settings),
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun App(vm: MagpieViewModel = viewModel()) {
    val state by vm.state.collectAsState()
    var tab by rememberSaveable { mutableStateOf(Tab.HOME) }
    val snackbar = remember { SnackbarHostState() }

    LaunchedEffect(state.message) {
        state.message?.let {
            snackbar.showSnackbar(it)
            vm.consumeMessage()
        }
    }

    Scaffold(
        topBar = {
            if (tab != Tab.WEB) {
                TopAppBar(
                    title = { Text(if (tab == Tab.HOME) "Magpie" else tab.label) },
                    actions = {
                        IconButton(onClick = { if (tab == Tab.LOG) vm.loadLog() else vm.refresh() }) {
                            Icon(Icons.Filled.Refresh, contentDescription = "刷新")
                        }
                    },
                )
            }
        },
        bottomBar = {
            NavigationBar {
                Tab.entries.forEach { t ->
                    NavigationBarItem(
                        selected = tab == t,
                        onClick = { tab = t },
                        icon = { Icon(t.icon, contentDescription = t.label) },
                        label = { Text(t.label) },
                    )
                }
            }
        },
        snackbarHost = { SnackbarHost(snackbar) },
    ) { pad ->
        Column(Modifier.padding(pad).fillMaxSize()) {
            if (state.busy) LinearProgressIndicator(Modifier.fillMaxWidth())
            when (state.env) {
                Env.CHECKING -> Centered("正在检查 Root 权限…")
                Env.NO_ROOT -> Centered("未获得 Root 权限。\n请在 KernelSU / Magisk / APatch 中授予 Magpie 超级用户权限后点右上角刷新。")
                Env.NO_MODULE -> Centered("未检测到 Magpie 模块。\n请先刷入 magpie-ksu 模块并重启。")
                Env.READY -> when (tab) {
                    Tab.HOME -> HomeScreen(state, vm, onOpenWeb = { tab = Tab.WEB })
                    Tab.WEB -> WebScreen(state.info)
                    Tab.LOG -> LogScreen(state, vm)
                    Tab.SETTINGS -> SettingsScreen(state, vm)
                }
            }
        }
    }
}

@Composable
private fun Centered(text: String) {
    Box(Modifier.fillMaxSize().padding(32.dp), contentAlignment = Alignment.Center) {
        Text(text, style = MaterialTheme.typography.bodyLarge)
    }
}

@Composable
private fun InfoRow(label: String, value: String) {
    Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Spacer(Modifier.width(16.dp))
        Text(value, fontFamily = FontFamily.Monospace, fontSize = 13.sp)
    }
}

@Composable
private fun HomeScreen(state: UiState, vm: MagpieViewModel, onOpenWeb: () -> Unit) {
    val info = state.info
    val ctx = LocalContext.current
    val clipboard = LocalClipboardManager.current
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Card(
            colors = CardDefaults.cardColors(
                containerColor = if (info.running) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.errorContainer
            ),
            modifier = Modifier.fillMaxWidth(),
        ) {
            Column(Modifier.padding(20.dp)) {
                Text(if (info.running) "运行中" else "已停止", style = MaterialTheme.typography.headlineSmall)
                Text(if (info.running) "PID ${info.pid}" else "点击启动以运行 magpie 网关", style = MaterialTheme.typography.bodyMedium)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            if (info.running) {
                OutlinedButton(onClick = vm::stop, enabled = !state.busy, modifier = Modifier.weight(1f)) { Text("停止") }
                Button(onClick = vm::restart, enabled = !state.busy, modifier = Modifier.weight(1f)) { Text("重启") }
            } else {
                Button(onClick = vm::start, enabled = !state.busy, modifier = Modifier.weight(1f)) { Text("启动") }
            }
        }
        Card(Modifier.fillMaxWidth()) {
            Column(Modifier.padding(16.dp)) {
                InfoRow("网关", info.addr)
                InfoRow("Web UI", if (info.webEnable) info.webAddr else "已关闭")
                InfoRow("magpie", info.magpieVersion)
                InfoRow("模块", info.moduleVersion)
                InfoRow("管理器", BuildConfig.VERSION_NAME)
                HorizontalDivider(Modifier.padding(vertical = 8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("开机自启", Modifier.weight(1f))
                    Switch(checked = info.autostart, onCheckedChange = vm::setAutostart, enabled = !state.busy)
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            FilledTonalButton(onClick = {
                clipboard.setText(AnnotatedString("http://${info.addr.replace("0.0.0.0", "127.0.0.1")}"))
            }, modifier = Modifier.weight(1f)) { Text("复制网关地址") }
            FilledTonalButton(
                onClick = { ctx.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(info.url))) },
                enabled = info.running && info.webEnable && info.url.isNotEmpty(),
                modifier = Modifier.weight(1f),
            ) { Text("浏览器打开") }
        }
        FilledTonalButton(onClick = onOpenWeb, enabled = info.running && info.webEnable, modifier = Modifier.fillMaxWidth()) {
            Text("在 App 内打开 Web UI（添加 Provider、订阅登录）")
        }
        Text(
            "客户端示例：OPENAI_BASE_URL=http://127.0.0.1:3425/v1、ANTHROPIC_BASE_URL=http://127.0.0.1:3425，API key 任意。",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
private fun WebScreen(info: Info) {
    if (!info.running || !info.webEnable || info.url.isEmpty()) {
        Centered("magpie 未运行或 Web UI 已关闭。")
        return
    }
    var webView by remember { mutableStateOf<WebView?>(null) }
    var canGoBack by remember { mutableStateOf(false) }
    BackHandler(enabled = canGoBack) { webView?.goBack() }
    AndroidView(
        modifier = Modifier.fillMaxSize(),
        factory = { ctx ->
            WebView(ctx).apply {
                settings.javaScriptEnabled = true
                settings.domStorageEnabled = true
                webViewClient = object : WebViewClient() {
                    override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) {
                        canGoBack = view.canGoBack()
                    }
                }
                loadUrl(info.url)
                webView = this
            }
        },
    )
}

@Composable
private fun LogScreen(state: UiState, vm: MagpieViewModel) {
    LaunchedEffect(Unit) { vm.loadLog() }
    Column(Modifier.fillMaxSize().padding(horizontal = 16.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilterChip(selected = state.logName == "serve", onClick = { vm.loadLog("serve") }, label = { Text("服务日志") })
            FilterChip(selected = state.logName == "module", onClick = { vm.loadLog("module") }, label = { Text("模块日志") })
        }
        Spacer(Modifier.height(8.dp))
        Card(Modifier.fillMaxSize().padding(bottom = 16.dp)) {
            SelectionContainer {
                Text(
                    state.log,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 11.sp,
                    lineHeight = 15.sp,
                    modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState(Int.MAX_VALUE))
                        .horizontalScroll(rememberScrollState()).padding(12.dp),
                )
            }
        }
    }
}

private fun hostOf(addr: String) = addr.substringBeforeLast(':', "127.0.0.1")
private fun portOf(addr: String) = addr.substringAfterLast(':', "")

@Composable
private fun SettingsScreen(state: UiState, vm: MagpieViewModel) {
    val info = state.info
    var port by remember(info.addr) { mutableStateOf(portOf(info.addr)) }
    var lan by remember(info.addr) { mutableStateOf(hostOf(info.addr) == "0.0.0.0") }
    var webEnable by remember(info.webEnable) { mutableStateOf(info.webEnable) }
    var webPort by remember(info.webAddr) { mutableStateOf(portOf(info.webAddr)) }
    var webLan by remember(info.webAddr) { mutableStateOf(hostOf(info.webAddr) == "0.0.0.0") }
    val valid = port.toIntOrNull() in 1..65535 && webPort.toIntOrNull() in 1..65535 && port != webPort

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Card(Modifier.fillMaxWidth()) {
            Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("网关", style = MaterialTheme.typography.titleMedium)
                OutlinedTextField(value = port, onValueChange = { port = it.filter(Char::isDigit) }, label = { Text("端口") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("局域网共享")
                        Text("监听 0.0.0.0；远程请求需 gateway key", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Switch(checked = lan, onCheckedChange = { lan = it })
                }
            }
        }
        Card(Modifier.fillMaxWidth()) {
            Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("Web UI", style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f))
                    Switch(checked = webEnable, onCheckedChange = { webEnable = it })
                }
                OutlinedTextField(value = webPort, onValueChange = { webPort = it.filter(Char::isDigit) }, label = { Text("端口") }, singleLine = true, enabled = webEnable, modifier = Modifier.fillMaxWidth())
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("局域网访问")
                        Text("持有带 key 的链接即可修改设置，谨慎开启", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Switch(checked = webLan, onCheckedChange = { webLan = it }, enabled = webEnable)
                }
            }
        }
        Button(
            onClick = {
                vm.saveConfig(
                    addr = "${if (lan) "0.0.0.0" else "127.0.0.1"}:$port",
                    webEnable = webEnable,
                    webAddr = "${if (webLan) "0.0.0.0" else "127.0.0.1"}:$webPort",
                )
            },
            enabled = valid && !state.busy,
            modifier = Modifier.fillMaxWidth(),
        ) { Text(if (info.running) "保存并重启服务" else "保存") }
        Text(
            "配置文件：/data/adb/magpie/magpie.conf\nProvider、订阅登录、gateway key 等请在 Web UI 中管理。",
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}
