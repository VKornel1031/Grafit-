package hu.grafit.ui

import android.os.Build
import android.content.Intent
import android.app.Activity
import hu.grafit.KretaLoginActivity
import hu.grafit.BuildConfig
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.animation.core.tween
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.Spring
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.Logout
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.layout.onSizeChanged
import hu.grafit.data.*
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.ui.graphics.graphicsLayer
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale

private val hu = Locale.forLanguageTag("hu-HU")
private val dateFormat = DateTimeFormatter.ofPattern("MMMM d., EEEE", hu)
private val timeFormat = DateTimeFormatter.ofPattern("HH:mm")
internal val seeds = listOf(Color(0xFF506A53), Color(0xFF51658F), Color(0xFF80547C), Color(0xFF99613D), Color(0xFF5F6368), Color(0xFF006C67), Color(0xFF8E4A5E))
private enum class Page(val title: String, val icon: ImageVector) {
    Home("Kezdőlap", Icons.Outlined.Home), Timetable("Órarend", Icons.Outlined.CalendarMonth),
    Grades("Jegyek", Icons.Outlined.School), Absences("Hiányzások", Icons.Outlined.EventBusy)
}

@Composable
fun GrafitApp(vm: GrafitViewModel) {
    val a = vm.appearance
    ApplyRefreshRate(a.refreshRate)
    val context = LocalContext.current
    val dark = a.mode == "dark" || (a.mode == "system" && isSystemInDarkTheme())
    val baseColors = if (a.christmas) christmasColors(dark) else if (a.dynamic && Build.VERSION.SDK_INT >= 31) {
        if (dark) dynamicDarkColorScheme(context) else dynamicLightColorScheme(context)
    } else if (dark) darkColorScheme(primary = lerp(seeds[a.color], Color.White, .45f), primaryContainer = seeds[a.color].copy(alpha = .35f),
        background = Color(0xFF111510), surface = Color(0xFF111510))
    else lightColorScheme(primary = seeds[a.color], primaryContainer = seeds[a.color].copy(alpha = .17f),
        background = Color(0xFFF8FAF5), surface = Color(0xFFF8FAF5))
    val tokens = remember(a.customCss) { ThemeCss.parse(a.customCss) }
    val colors = customColors(if (dark && a.pureBlack) baseColors.copy(background = Color.Black, surface = Color.Black) else baseColors, tokens)
    ApplySystemBars(contrastColor(colors.surface) == Color.White,
        contrastColor(if (a.pillNavigation) colors.background else colors.surfaceContainerLow) == Color.White)
    CompositionLocalProvider(LocalAppearance provides a, LocalThemeTokens provides tokens) {
    MaterialTheme(colorScheme = colors, typography = remember(a.textScale, a.fontFamily) { customTypography(a) }, shapes = Shapes(medium = RoundedCornerShape(a.radius.dp),
        large = RoundedCornerShape(a.radius.dp), extraLarge = RoundedCornerShape((a.radius + 8).dp))) {
        Box(Modifier.fillMaxSize()) {
            var burst by remember { mutableIntStateOf(0) }
            val reducedMotion = rememberReducedMotion()
            val haptics = LocalHapticFeedback.current
            val celebrationsOn by rememberUpdatedState(a.celebrations && !reducedMotion)
            val hapticsOn by rememberUpdatedState(a.haptics)
            val celebrate = remember {
                {
                    if (celebrationsOn) {
                        burst++
                        if (hapticsOn) haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    }
                }
            }
            GradeCelebrationWatcher(vm.data?.grades, a.hideGrades, celebrate)
            CompositionLocalProvider(LocalCelebrate provides celebrate) {
                Surface(Modifier.fillMaxSize()) { AppContent(vm) }
            }
            if (a.christmas && a.snow && !reducedMotion) Snowfall(dark)
            Confetti(burst)
        }
        UpdatePrompt(vm.updates)
    }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun AppContent(vm: GrafitViewModel) {
    val pager = rememberPagerState(pageCount = { Page.entries.size })
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val page = Page.entries[pager.targetPage]
    val launchActivity = androidx.activity.compose.LocalActivity.current
    var tools by rememberSaveable { mutableStateOf(false) }
    var simulator by rememberSaveable { mutableStateOf(false) }
    var simulatorSubject by rememberSaveable { mutableStateOf<String?>(null) }
    var subject by rememberSaveable { mutableStateOf<String?>(null) }
    val gradeListState = rememberLazyListState()
    var floatingBarHeight by remember { mutableStateOf(72.dp) }
    val density = LocalDensity.current
    LaunchedEffect(Unit) { if (launchActivity?.intent?.hasExtra("tool") == true) tools = true }
    fun navigate(target: Page) {
        if (vm.appearance.haptics) haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        scope.launch { pager.animateScrollToPage(target.ordinal, animationSpec = tween(FirkaMotion.tabMillis, easing = FirkaMotion.easeInOut)) }
    }
    var settings by rememberSaveable { mutableStateOf(false) }
    var settingsPage by rememberSaveable { mutableStateOf<SettingsPage?>(null) }
    var tool by rememberSaveable { mutableStateOf<String?>(null) }
    var login by rememberSaveable { mutableStateOf(false) }
    var profileMenu by rememberSaveable { mutableStateOf(false) }
    var logoutDialog by remember { mutableStateOf(false) }
    val context = LocalContext.current
    val loginLauncher = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        login = false
        if (result.resultCode == Activity.RESULT_OK) {
            val code = result.data?.getStringExtra(KretaLoginActivity.CODE)
            val verifier = result.data?.getStringExtra(KretaLoginActivity.VERIFIER)
            if (!code.isNullOrBlank() && !verifier.isNullOrBlank()) vm.login(code, verifier)
        }
    }
    fun openLogin() {
        if (login || vm.profileBusy) return
        login = true
        loginLauncher.launch(Intent(context, KretaLoginActivity::class.java))
    }
    val active = vm.signedIn || vm.demo
    LaunchedEffect(active) { if (active) login = false }
    LaunchedEffect(vm.appearance) {
        if ((page == Page.Grades && !vm.appearance.showGrades) ||
            (page == Page.Absences && !vm.appearance.showAbsences)) pager.scrollToPage(Page.Home.ordinal)
    }
    fun goBack() {
        when {
            settings && (settingsPage == SettingsPage.Cards || settingsPage == SettingsPage.Advanced || settingsPage == SettingsPage.SubjectColors) -> settingsPage = SettingsPage.Appearance
            settings && settingsPage != null -> settingsPage = null
            settings -> settings = false
            login -> login = false
            simulator -> simulator = false
            subject != null -> subject = null
            tools && tool == "messages" && vm.messageBackHandler != null -> vm.messageBackHandler?.invoke()
            tools && tool != null -> tool = null
            tools -> tools = false
            else -> navigate(Page.Home)
        }
    }
    BackHandler(settings || login || tools || simulator || subject != null || page != Page.Home) { goBack() }
    val showNavigation = active && !settings && !login && !tools && !simulator && subject == null
    val floatingNavigation = showNavigation && vm.appearance.pillNavigation
    val bottomInset = if (floatingNavigation) floatingBarHeight + 24.dp else 0.dp
    val visiblePages = Page.entries.filter { (it != Page.Grades || vm.appearance.showGrades) &&
        (it != Page.Absences || vm.appearance.showAbsences) }
    val detailState = remember { DetailHostState() }
    DetailHost(detailState, vm, onSubject = { subject = it },
        onSimulator = { simulatorSubject = it; simulator = true }) { hostModifier ->
    Scaffold(modifier = hostModifier,
        topBar = {
            if (active || login) {
            val pill = vm.appearance.pillToolbar
            Surface(modifier = if (pill) Modifier.statusBarsPadding().padding(horizontal = 12.dp, vertical = 8.dp) else Modifier,
                shape = if (pill) CircleShape else RoundedCornerShape(0.dp),
                color = if (pill) MaterialTheme.colorScheme.surfaceContainer else MaterialTheme.colorScheme.surface,
                shadowElevation = if (pill) 2.dp else 0.dp) {
            TopAppBar(windowInsets = if (pill) WindowInsets(0, 0, 0, 0) else TopAppBarDefaults.windowInsets,
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.Transparent), title = {
                    val title = if (settings) settingsPage?.title ?: "Beállítások" else if (login) "KRÉTA bejelentkezés" else if (simulator) "Mi lenne, ha?"
                        else if (subject != null) "Tantárgy" else if (tools) tool?.let { toolTitle(it) } ?: "Eszközök" else "grafit"
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(title, fontWeight = FontWeight.SemiBold)
                        if (title == "grafit" && vm.appearance.christmas) {
                            Spacer(Modifier.width(8.dp))
                            Icon(Icons.Outlined.AcUnit, null, Modifier.size(20.dp), tint = MaterialTheme.colorScheme.primary)
                        }
                    }
                }, navigationIcon = {
                if (settings || login || tools || simulator || subject != null) IconButton(onClick = { goBack() }) {
                    Icon(Icons.AutoMirrored.Outlined.ArrowBack, "Vissza") }
            }, actions = {
                if (active && !settings && !login) {
                    ProfileBubble(vm, profileMenu, onClick = { profileMenu = true })
                }
            })
            }
            }
        }, bottomBar = {
            if (showNavigation && !vm.appearance.pillNavigation) {
                NavigationBar(containerColor = MaterialTheme.colorScheme.surfaceContainerLow, tonalElevation = 0.dp) {
                    visiblePages.forEach { item ->
                        NavigationBarItem(selected = page == item, onClick = { navigate(item) },
                            icon = { Icon(item.icon, if (!vm.appearance.navigationLabels && page != item) item.title else null) },
                            alwaysShowLabel = vm.appearance.navigationLabels, label = { Text(item.title) })
                    }
                }
            }
        }
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding).consumeWindowInsets(padding)) {
            Column(Modifier.fillMaxSize()) {
                vm.error?.let { error ->
                    Surface(color = MaterialTheme.colorScheme.errorContainer) {
                        Column(Modifier.fillMaxWidth().padding(16.dp)) {
                            Text(error, color = MaterialTheme.colorScheme.onErrorContainer)
                            FlowRow {
                                if (active) TextButton(onClick = vm::reload, enabled = !vm.busy) { Text("Újrapróbálás") }
                                if (vm.signedIn && vm.authenticationRequired) TextButton(onClick = { openLogin() }, enabled = !vm.profileBusy) { Text("Bejelentkezés újra") }
                                TextButton(onClick = vm::dismissError) { Text("Bezárás") }
                            }
                        }
                    }
                }
                if (active && vm.studentMode.mode != StudentMode.Original) {
                    Surface(color = MaterialTheme.colorScheme.secondaryContainer) {
                        Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text("${vm.studentMode.mode.title} · helyi nézet", Modifier.weight(1f), style = MaterialTheme.typography.labelMedium)
                            TextButton(onClick = { vm.configureStudentMode(vm.studentMode.copy(mode = StudentMode.Original)) }) { Text("Eredeti") }
                        }
                    }
                }
                val route = when {
                    !active -> "welcome"
                    settings -> "settings"
                    simulator -> "simulator"
                    subject != null -> "subject"
                    tools -> "tools"
                    else -> "content"
                }
                AnimatedContent(targetState = route to subject, contentKey = { it.first }, modifier = Modifier.weight(1f), label = "screenTransition",
                    transitionSpec = {
                        ((fadeIn(tween(FirkaMotion.enterMillis, easing = FirkaMotion.easeOut)) +
                            slideInVertically(tween(FirkaMotion.enterMillis, easing = FirkaMotion.easeOut)) { it * 4 / 100 }) togetherWith
                            (fadeOut(tween(FirkaMotion.exitMillis, easing = FirkaMotion.easeIn)) +
                            slideOutVertically(tween(FirkaMotion.exitMillis, easing = FirkaMotion.easeIn)) { it * 4 / 100 })).using(null)
                    }) { (currentRoute, currentSubject) ->
                    when (currentRoute) {
                        "welcome" -> Welcome(vm, onLogin = { openLogin() })
                        "settings" -> Settings(vm, settingsPage, onPage = { settingsPage = it })
                        "simulator" -> SimulatorScreen(vm, initialSubject = simulatorSubject)
                        "subject" -> SubjectScreen(vm, currentSubject.orEmpty(), onSimulator = {
                            simulatorSubject = currentSubject; simulator = true
                        })
                        "tools" -> ToolsScreen(vm, tool, onTool = { tool = it }, onAddAccount = { openLogin() })
                        else -> Column(Modifier.fillMaxSize()) {
                            if (vm.demo) Text("Bemutató mód · mintaadatok", Modifier.fillMaxWidth()
                                .background(MaterialTheme.colorScheme.secondaryContainer).padding(horizontal = 20.dp, vertical = 8.dp),
                                style = MaterialTheme.typography.labelMedium)
                            PullToRefreshBox(isRefreshing = vm.busy, onRefresh = { if (!vm.busy) vm.reload() }, modifier = Modifier.fillMaxSize()) {
                            HorizontalPager(state = pager, modifier = Modifier.fillMaxSize(), key = { it }) { index ->
                                when (Page.entries[index]) {
                                    Page.Home -> Home(vm, { navigate(Page.Timetable) }, { navigate(Page.Grades) }, bottomInset)
                                    Page.Timetable -> Timetable(vm, bottomInset)
                                    Page.Grades -> Grades(vm, gradeListState, bottomInset,
                                        onSimulator = { simulatorSubject = null; simulator = true }, onSubject = { subject = it })
                                    Page.Absences -> Absences(vm, bottomInset)
                                }
                            }
                            }
                        }
                    }
                }
            }
            if (floatingNavigation) {
                Box(Modifier.align(Alignment.BottomCenter).fillMaxWidth().padding(horizontal = 24.dp, vertical = 12.dp),
                    contentAlignment = Alignment.Center) {
                    FloatingNavigation(
                        destinations = visiblePages.map { it.title to it.icon }, selected = visiblePages.indexOf(page),
                        labels = vm.appearance.navigationLabels, onSelect = { navigate(visiblePages[it]) },
                        modifier = Modifier.widthIn(max = 480.dp).fillMaxWidth().onSizeChanged {
                            floatingBarHeight = with(density) { it.height.toDp() }
                        })
                }
            }
            // Draw above the content without participating in its vertical layout.
            if (vm.busy) LinearProgressIndicator(Modifier.fillMaxWidth().align(Alignment.TopCenter))
        }
    }
    }
    if (profileMenu && active) ProfileMenu(vm, onDismiss = { profileMenu = false },
        onSettings = { settingsPage = null; settings = true }, onTools = { simulator = false; subject = null; tool = null; tools = true }, onLogout = { logoutDialog = true })
    if (logoutDialog) AlertDialog(onDismissRequest = { logoutDialog = false }, title = { Text("Kijelentkezés?") },
        text = { Text("A mentett munkamenet és az iskolai adatok törlődnek erről az eszközről.") },
        confirmButton = { TextButton(onClick = { vm.logout(); settings = false; logoutDialog = false }) { Text("Kijelentkezés") } },
        dismissButton = { TextButton(onClick = { logoutDialog = false }) { Text("Mégse") } })
}

@Composable
private fun Heading(title: String, subtitle: String? = null) {
    Column(Modifier.padding(top = 8.dp, bottom = 8.dp)) {
        if (subtitle != null) Text(subtitle, style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary)
        Text(title, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.SemiBold)
    }
}
@Composable
private fun Section(title: String, action: String? = null, onClick: () -> Unit = {}) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
        if (action != null) TextButton(onClick = onClick) { Text(action) }
    }
}
@Composable
private fun Empty(message: String) {
    Text(message, Modifier.fillMaxWidth().padding(vertical = 24.dp), color = MaterialTheme.colorScheme.onSurfaceVariant)
}
@Composable
private fun Home(vm: GrafitViewModel, timetable: () -> Unit, grades: () -> Unit, bottomInset: Dp) {
    val data = vm.data
    var selectedMessage by remember { mutableStateOf<SchoolTask?>(null) }
    var allTasks by rememberSaveable { mutableStateOf(false) }
    val now by produceState(LocalDateTime.now(schoolZone)) {
        while (true) {
            value = LocalDateTime.now(schoolZone)
            delay(30_000)
        }
    }
    val dayDate = now.toLocalDate()
    val dailyLessons = remember(data?.lessons, dayDate) { data?.lessons.orEmpty().filter { it.start.toLocalDate() == dayDate } }
    val day = schoolDay(dailyLessons, now)
    val next = day.next
    val recent = remember(data?.grades) { data?.grades.orEmpty().sortedByDescending { it.date }.take(3) }
    val tasks = remember(data?.tasks) { data?.tasks.orEmpty().sortedByDescending { it.date } }
    val shownTasks = if (allTasks) tasks else tasks.take(3)
    FirkaLoadedContent(loaded = data != null) {
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(start = 20.dp, top = 20.dp, end = 20.dp, bottom = 20.dp + bottomInset), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        item {
            Heading("Szia, ${vm.profile.displayName.ifBlank { vm.displayName.substringAfterLast(' ') }}!", today().format(dateFormat).replaceFirstChar { it.uppercase(hu) })
            val syncLabel = if (data == null || data.syncedAt == 0L) "Első szinkronizálás folyamatban…"
                else "Frissítve " + java.time.Instant.ofEpochMilli(data.syncedAt).atZone(schoolZone).format(DateTimeFormatter.ofPattern("MM. dd. HH:mm")) + " · húzd le a frissítéshez"
            Text(syncLabel, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        if (vm.appearance.christmas) item { ChristmasBanner(dayDate) }
        item {
            GrafitCard(color = MaterialTheme.colorScheme.primaryContainer, onClick = timetable) {
                Column(Modifier.fillMaxWidth().background(Brush.linearGradient(listOf(
                    MaterialTheme.colorScheme.primaryContainer, MaterialTheme.colorScheme.tertiaryContainer.copy(alpha = .55f)
                ))).padding(24.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.Schedule, null, Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(when (day.status) {
                            SchoolDayStatus.Ongoing -> "MOST TART"
                            SchoolDayStatus.Upcoming -> "KÖVETKEZŐ ÓRA"
                            SchoolDayStatus.Finished -> "MÁRA VÉGEZTÉL"
                            SchoolDayStatus.NoClasses -> "SZABAD NAP"
                        }, style = MaterialTheme.typography.labelMedium)
                    }
                    Spacer(Modifier.height(20.dp))
                    Text(next?.subject ?: if (day.status == SchoolDayStatus.NoClasses) "Ma nincsenek óráid." else "Mára nincs több órád.", style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Medium)
                    Spacer(Modifier.height(8.dp))
                    Text(next?.let { "${it.start.toLocalDate()} · ${it.start.format(timeFormat)}–${it.end.format(timeFormat)}" } ?: if (day.status == SchoolDayStatus.NoClasses) "A letöltött órarend szerint ma nincs tanítás." else "Az összes mai tanórád véget ért. Jó pihenést!")
                    if (next != null) Text(listOf(next.room, next.teacher).filter { it.isNotBlank() }.joinToString(" · "),
                        Modifier.padding(top = 4.dp), style = MaterialTheme.typography.bodyMedium)
                    if (next != null && next.start < now) {
                        val duration = java.time.Duration.between(next.start, next.end).seconds.coerceAtLeast(1)
                        val progress = (java.time.Duration.between(next.start, now).seconds.toFloat() / duration).coerceIn(0f, 1f)
                        Spacer(Modifier.height(20.dp))
                        LinearProgressIndicator(progress = { progress }, modifier = Modifier.fillMaxWidth())
                        Text("${java.time.Duration.between(now, next.end).toMinutes().coerceAtLeast(0)} perc az óra végéig",
                            Modifier.padding(top = 8.dp), style = MaterialTheme.typography.labelMedium)
                    }
                }
            }
        }
        if (vm.appearance.homeMetrics) item {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Metric("Átlag", if (vm.appearance.hideGrades) "••" else average(data?.grades.orEmpty())?.let { "%.2f".format(hu, it) } ?: "—", Modifier.weight(1f))
                Metric("Mai óra", "${day.lessons.size}", Modifier.weight(1f))
            }
        }
        if (vm.appearance.homeGrades) {
        item { Section("Legutóbbi jegyek", "Összes", grades) }
        if (recent.isEmpty()) item { Empty("Még nincsenek megjeleníthető jegyek.") }
        items(recent) { GradeRow(it, vm.appearance) }
        }
        if (vm.appearance.homeTasks) {
        item { Section("Teendők és hírek", if (tasks.size > 3) (if (allTasks) "Kevesebb" else "Mind (${tasks.size})") else null) { allTasks = !allTasks } }
        if (tasks.isEmpty()) item { Empty("Nincs megjeleníthető teendő vagy hír.") }
        items(shownTasks) { task ->
            val anchor = rememberDetailAnchor()
            val opener = LocalDetailOpener.current
            GrafitCard(Modifier.detailAnchor(anchor), onClick = {
                opener?.invoke(DetailTarget.TaskItem(task), anchor.bounds) ?: run { selectedMessage = task }
            }) {
                Column(Modifier.fillMaxWidth().padding(20.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("${task.kind} · ${task.date}", Modifier.weight(1f, fill = false), style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.primary)
                        val due = dueLabel(task, dayDate)
                        if (due != null && vm.study.entries.none { it.examKey == "kreta:" + taskKey(task) && it.done }) {
                            Spacer(Modifier.width(8.dp))
                            DueBadge(due)
                        }
                    }
                    Text(task.subject, style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(vertical = 8.dp))
                    Text(android.text.Html.fromHtml(task.text, android.text.Html.FROM_HTML_MODE_COMPACT).toString(), style = MaterialTheme.typography.bodyMedium,
                        maxLines = 3, overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis)
                    Text("Részletek megnyitása", Modifier.padding(top = 8.dp), style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary)
                }
            }
        }
        }
        if (vm.appearance.homeTimetable) {
        item { Section("A mai napod", "Órarend", timetable) }
        val lessons = dailyLessons
        if (lessons.isEmpty()) item { Empty("Erre a napra nincs tanóra.") }
        items(lessons) { LessonRow(it, vm.appearance, vm.data?.tasks.orEmpty()) }
        }
    }
    }
    selectedMessage?.let { MessageDetailDialog(it) { selectedMessage = null } }
}
/** "Holnapra" for homework and tests due tomorrow, "Mára" for today; nothing for news or later deadlines. */
internal fun dueLabel(task: SchoolTask, today: java.time.LocalDate): String? {
    if (task.kind != "Házi feladat" && task.kind != "Dolgozat") return null
    val date = runCatching { java.time.LocalDate.parse(task.date.take(10)) }.getOrNull() ?: return null
    return when (date) { today.plusDays(1) -> "Holnapra"; today -> "Mára"; else -> null }
}
@Composable
private fun DueBadge(label: String) {
    val tomorrow = label == "Holnapra"
    val container = if (tomorrow) MaterialTheme.colorScheme.tertiaryContainer else MaterialTheme.colorScheme.errorContainer
    Surface(shape = CircleShape, color = container,
        contentColor = if (tomorrow) MaterialTheme.colorScheme.onTertiaryContainer else MaterialTheme.colorScheme.onErrorContainer) {
        Row(Modifier.padding(horizontal = 10.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Outlined.Schedule, null, Modifier.size(14.dp))
            Spacer(Modifier.width(4.dp))
            Text(label, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.SemiBold)
        }
    }
}
@Composable
private fun Metric(label: String, value: String, modifier: Modifier) {
    GrafitCard(modifier) {
        Column(Modifier.padding(20.dp)) {
            Icon(Icons.Outlined.Insights, null, Modifier.size(22.dp), tint = MaterialTheme.colorScheme.primary)
            Spacer(Modifier.height(14.dp))
            Text(value, style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Medium)
            Spacer(Modifier.height(6.dp))
            Text(label, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}
@Composable
private fun LessonRow(lesson: Lesson, a: Appearance, tasks: List<SchoolTask>) {
    var details by remember(lesson.id) { mutableStateOf(false) }
    val anchor = rememberDetailAnchor()
    val opener = LocalDetailOpener.current
    GrafitCard(Modifier.detailAnchor(anchor), onClick = {
        opener?.invoke(DetailTarget.LessonItem(lesson), anchor.bounds) ?: run { details = true }
    }) {
        Row(Modifier.fillMaxWidth().padding(if (a.compact) 12.dp else 18.dp), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.width(56.dp)) {
                Text(lesson.start.format(timeFormat), fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.bodyMedium)
                Text(lesson.end.format(timeFormat), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Box(Modifier.width(3.dp).height(36.dp).background(subjectColor(lesson.subject) ?: MaterialTheme.colorScheme.primary, CircleShape))
            Column(Modifier.weight(1f).padding(start = 14.dp)) {
                Text(lesson.subject, fontWeight = FontWeight.Medium)
                Text(listOf(lesson.room, lesson.teacher).filter { it.isNotEmpty() }.joinToString(" · "), style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (lesson.state == "Elmaradt") Text("Elmaradt", color = MaterialTheme.colorScheme.error)
            }
            Icon(Icons.Outlined.ChevronRight, "Óra részletei")
        }
    }
    if (details) LessonDetailDialog(lesson, tasks) { details = false }
}
@Composable
internal fun GradeRow(grade: Grade, a: Appearance) {
    var revealed by remember(grade.id, a.hideGrades) { mutableStateOf(!a.hideGrades) }
    var expanded by remember(grade.id) { mutableStateOf(false) }
    val flip by animateFloatAsState(if (revealed) 0f else 180f,
        spring(dampingRatio = .72f, stiffness = Spring.StiffnessMediumLow), label = "gradeReveal")
    val anchor = rememberDetailAnchor()
    val opener = LocalDetailOpener.current
    val celebrate = LocalCelebrate.current
    GrafitCard(modifier = Modifier.animateContentSize().detailAnchor(anchor), onClick = {
        when {
            !revealed -> {
                revealed = true
                if (GradeCelebrations.isFresh(grade, today())) celebrate()
            }
            opener != null -> opener(DetailTarget.GradeItem(grade), anchor.bounds)
            else -> expanded = !expanded
        }
    }) {
        Row(Modifier.fillMaxWidth().padding(if (a.compact) 12.dp else 18.dp), verticalAlignment = Alignment.CenterVertically) {
            val badge = if (flip < 90f) gradeContainer(grade.number) else MaterialTheme.colorScheme.secondaryContainer
            val accent = if (flip < 90f) gradeAccent(grade.number) else null
            Surface(shape = MaterialTheme.shapes.medium, color = badge, contentColor = contrastColor(badge),
                border = accent?.let { BorderStroke(2.dp, it) },
                modifier = Modifier.graphicsLayer { rotationY = flip; cameraDistance = 8 * density }) {
                Text(if (flip < 90f) grade.value else "•", Modifier.graphicsLayer { rotationY = if (flip < 90f) 0f else 180f }
                    .padding(horizontal = 17.dp, vertical = 10.dp), style = MaterialTheme.typography.titleLarge)
            }
            Column(Modifier.padding(start = 16.dp).weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    SubjectDot(grade.subject, Modifier.padding(end = 8.dp))
                    Text(grade.subject, fontWeight = FontWeight.Medium)
                }
                Text(grade.topic.ifBlank { "Értékelés" }, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Text("${grade.date} · ${grade.weight}%", style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (expanded) Text(grade.teacher, Modifier.padding(top = 8.dp), style = MaterialTheme.typography.bodyMedium)
            }
            Icon(Icons.Outlined.ChevronRight, if (revealed) "Jegy részletei" else "Jegy felfedése")
        }
    }
}
@Composable
private fun Timetable(vm: GrafitViewModel, bottomInset: Dp) {
    val date = vm.date
    Column(Modifier.fillMaxSize().padding(horizontal = 20.dp)) {
        Heading("Órarend", date.format(DateTimeFormatter.ofPattern("yyyy. MMMM", hu)))
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
            IconButton(onClick = { vm.selectDate(date.minusDays(7)) }, enabled = !vm.busy) { Icon(Icons.Outlined.ChevronLeft, "Előző hét") }
            TextButton(onClick = { vm.selectDate(today()) }, enabled = !vm.busy, modifier = Modifier.weight(1f)) {
                Text(if (date == today()) "Ma" else date.format(DateTimeFormatter.ofPattern("MMM d., EEEE", hu)),
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center)
            }
            IconButton(onClick = { vm.selectDate(date.plusDays(7)) }, enabled = !vm.busy) { Icon(Icons.Outlined.ChevronRight, "Következő hét") }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            val monday = date.minusDays((date.dayOfWeek.value - 1).toLong())
            val lessonDays = vm.data?.lessons.orEmpty().map { it.start.toLocalDate() }.toSet()
            // Weekends only take room when they have lessons or are the selected day.
            (0L..6L).map { monday.plusDays(it) }.filter { it.dayOfWeek.value <= 5 || it == date || it in lessonDays }.forEach { day ->
                val selected = day == date
                Surface(onClick = { if (!vm.busy) vm.selectDate(day) }, modifier = Modifier.weight(1f), shape = RoundedCornerShape(18.dp),
                    color = if (selected) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surface) {
                    Column(Modifier.padding(vertical = 14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(day.format(DateTimeFormatter.ofPattern("EEEEE", hu)), style = MaterialTheme.typography.labelSmall)
                        Spacer(Modifier.height(8.dp)); Text("${day.dayOfMonth}", fontWeight = FontWeight.SemiBold)
                    }
                }
            }
        }
        Spacer(Modifier.height(16.dp))
        AnimatedContent(targetState = date, label = "timetableDate", transitionSpec = {
            val direction = if (targetState > initialState) 1 else -1
            (slideInHorizontally(tween(FirkaMotion.enterMillis, easing = FirkaMotion.easeInOut)) { it * direction } togetherWith
                slideOutHorizontally(tween(FirkaMotion.enterMillis, easing = FirkaMotion.easeInOut)) { -it * direction }).using(null)
        }) { shownDate ->
            val shownLessons = vm.data?.lessons.orEmpty().filter { it.start.toLocalDate() == shownDate }
            LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp), contentPadding = PaddingValues(bottom = 20.dp + bottomInset)) {
                if (shownLessons.none { it.hasSubject && it.state != "Elmaradt" }) item { Empty("Ezen a napon nincsenek tanóráid a letöltött órarend szerint.") }
                items(shownLessons) { LessonRow(it, vm.appearance, vm.data?.tasks.orEmpty()) }
            }
        }
    }
}
@Composable
private fun Grades(vm: GrafitViewModel, listState: LazyListState, bottomInset: Dp,
                   onSimulator: () -> Unit, onSubject: (String) -> Unit) {
    val subjects = remember(vm.data) {
        val collator = java.text.Collator.getInstance(hu)
        vm.data?.gradeSummaries().orEmpty().sortedWith { a, b -> collator.compare(a.name, b.name) }
    }
    val yearly = remember(subjects) { annualAverageOfSubjects(subjects)?.let(::roundedGradeAverage) }
    val scholarship = technikumScholarshipEstimate(yearly)
    val hidden = vm.appearance.hideGrades
    val uriHandler = androidx.compose.ui.platform.LocalUriHandler.current
    var scholarshipInfo by remember { mutableStateOf(false) }
    if (scholarshipInfo) AlertDialog(onDismissRequest = { scholarshipInfo = false }, title = { Text("Átlag és ösztöndíj") },
        text = { Text("Az éves átlag az elérhető, súlyozott tantárgyi átlagok számtani átlaga, nem a bizonyítvány átlaga. " +
            "Az ösztöndíj a jelenlegi átlag alapján becsült összeg a technikumi szakirányú oktatásra. " +
            "A hivatalos összeg az előző tanév év végi osztályzataitól és a jogosultságtól függ. " +
            "Ágazati alapoktatásban jogosultság esetén havi 8 000 Ft jár. " +
            "Hiányzó vagy 2,00 alatti átlagnál nem adunk becslést.") },
        confirmButton = { TextButton(onClick = { scholarshipInfo = false }) { Text("Rendben") } },
        dismissButton = { TextButton(onClick = { uriHandler.openUri("https://szfszc.hu/kepzesek/osztondijak") }) { Text("Szabályok · SZFSZC") } })
    LazyColumn(modifier = Modifier.testTag("subjects"), state = listState, contentPadding = PaddingValues(start = 20.dp, top = 20.dp, end = 20.dp, bottom = 20.dp + bottomInset), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        item { Heading("Jegyeid", "Tantárgyak és átlagok") }
        item {
            Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                GradeSummaryWidget("Éves átlag", if (hidden) "••" else yearly?.let { "%.2f".format(hu, it) } ?: "—",
                    "Tantárgyi átlagok átlaga", Icons.Outlined.Insights, Modifier.weight(1f).fillMaxHeight())
                GradeSummaryWidget("Becsült ösztöndíj",
                    if (hidden) "••" else scholarship?.let { java.text.NumberFormat.getIntegerInstance(hu).format(it) + " Ft" } ?: "—",
                    "havonta, a mostani átlagod alapján", Icons.Outlined.AccountBalanceWallet, Modifier.weight(1f).fillMaxHeight())
            }
            TextButton(onClick = { scholarshipInfo = true }) {
                Icon(Icons.Outlined.Info, null, Modifier.size(18.dp)); Spacer(Modifier.width(8.dp)); Text("Hogyan számoljuk?")
            }
        }
        item {
            GrafitCard(modifier = Modifier.fillMaxWidth(), onClick = onSimulator) {
                Row(Modifier.fillMaxWidth().padding(20.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("Mi lenne, ha?", style = MaterialTheme.typography.titleMedium)
                        Text("Próbajegyek, célátlag és ösztöndíj", style = MaterialTheme.typography.bodySmall)
                    }
                    Icon(Icons.Outlined.ChevronRight, null)
                }
            }
        }
        if (subjects.isEmpty()) item { Empty("Még nincsenek tantárgyak vagy jegyek.") }
        subjects.forEach { summary ->
            val name = summary.name
            val grades = summary.grades
            item(key = "subject:$name") {
                GrafitCard(modifier = Modifier.animateItem(), onClick = { onSubject(name) }) {
                    Row(Modifier.fillMaxWidth().padding(if (vm.appearance.compact) 12.dp else 18.dp),
                        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text(name, Modifier.weight(1f), fontWeight = FontWeight.Medium)
                        Text(if (hidden) "••" else average(grades)?.let { "%.2f".format(hu, roundedGradeAverage(it)) } ?: "—",
                            style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold,
                            color = MaterialTheme.colorScheme.primary)
                        Icon(Icons.Outlined.ChevronRight, "Tantárgy megnyitása")
                    }
                }
            }
        }
    }
}

@Composable
private fun GradeSummaryWidget(label: String, value: String, description: String, icon: ImageVector, modifier: Modifier) {
    GrafitCard(modifier) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Icon(icon, null, Modifier.size(22.dp), tint = MaterialTheme.colorScheme.primary)
            Text(label, style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Spacer(Modifier.weight(1f))
            Text(value, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.SemiBold)
            Text(description, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}
@Composable
private fun Absences(vm: GrafitViewModel, bottomInset: Dp) {
    val all = vm.data?.absences.orEmpty()
    LazyColumn(contentPadding = PaddingValues(start = 20.dp, top = 20.dp, end = 20.dp, bottom = 20.dp + bottomInset), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        item { Heading("Hiányzások") }
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Metric("Igazolt", "${all.count { it.state == "Igazolt" }}", Modifier.weight(1f))
                Metric("Igazolatlan", "${all.count { it.state == "Igazolatlan" }}", Modifier.weight(1f))
            }
        }
        if (all.isEmpty()) item { Empty("Nincsenek hiányzások.") }
        items(all.sortedByDescending { it.date }) { absence ->
            GrafitCard() {
                Column(Modifier.fillMaxWidth().padding(20.dp)) {
                    Text(absence.subject, fontWeight = FontWeight.SemiBold)
                    Text("${absence.date} · ${when(absence.state) { "Igazolando" -> "Igazolásra vár"; else -> absence.state.ifBlank { "Ismeretlen állapot" } }}",
                        color = if (absence.state == "Igazolatlan") MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant)
                    if (absence.minutes > 0) Text("${absence.minutes} perc késés")
                }
            }
        }
    }
}
