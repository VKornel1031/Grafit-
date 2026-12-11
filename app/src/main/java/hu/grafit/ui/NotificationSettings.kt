package hu.grafit.ui

import android.Manifest
import android.content.Intent
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Edit
import androidx.compose.material.icons.outlined.Notifications
import androidx.compose.material.icons.outlined.Timer
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleResumeEffect
import hu.grafit.data.*
import hu.grafit.notifications.SchoolNotifications

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun NotificationSettings(vm: GrafitViewModel) {
    val context = LocalContext.current
    val options = vm.notificationOptions
    var allowed by remember { mutableStateOf(SchoolNotifications.canNotify(context)) }
    var denied by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<SchoolEventKind?>(null) }
    LifecycleResumeEffect(Unit) {
        allowed = SchoolNotifications.canNotify(context)
        SchoolNotifications.schedule(context)
        onPauseOrDispose { }
    }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        allowed = SchoolNotifications.canNotify(context)
        denied = !granted
        vm.configureNotifications(vm.notificationOptions.copy(enabled = granted && allowed))
    }
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        SettingsGroup {
            SettingToggle("Iskolai értesítések", options.enabled, "Háttérellenőrzés kb. 15 percenként") { enabled ->
                if (!enabled) vm.configureNotifications(options.copy(enabled = false))
                else if (Build.VERSION.SDK_INT >= 33 && !allowed) permission.launch(Manifest.permission.POST_NOTIFICATIONS)
                else if (allowed) vm.configureNotifications(options.copy(enabled = true))
                else denied = true
            }
        }
        if (denied || (options.enabled && !allowed)) Text("Az értesítéseket az Android beállításaiban is engedélyezned kell.",
            color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
        NotificationBackgroundInfo(options.enabled && allowed && vm.signedIn) { SchoolNotifications.checkNow(context) }
        SettingsLabel("Miről kapj értesítést?")
        SettingsGroup {
            SchoolEventKind.entries.forEach { kind ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) {
                        SettingToggle(kind.label, kind in options.categories) { checked ->
                            vm.configureNotifications(options.copy(categories = if (checked) options.categories + kind else options.categories - kind))
                        }
                    }
                    IconButton(onClick = { editing = kind }) { Icon(Icons.Outlined.Edit, "${kind.label} szövege") }
                }
            }
        }
        SettingsLabel("Gyengébb jegy határa")
        SettingsGroup {
            Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                    (1..4).forEach { number ->
                        SegmentedButton(selected = options.badGradeThreshold == number, onClick = { vm.configureNotifications(options.copy(badGradeThreshold = number)) },
                            shape = SegmentedButtonDefaults.itemShape(number - 1, 4)) { Text("$number") }
                    }
                }
                SettingsHint("Ennél a jegynél vagy rosszabbnál a gyengébbjegy-szöveg jön.")
            }
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            FilledTonalButton(shape = CircleShape, modifier = Modifier.weight(1f), onClick = { SchoolNotifications.post(context, SchoolEvent("preview", SchoolEventKind.Grade,
                mapOf("tantargy" to "Matematika", "jegy" to "5", "tema" to "Mintaértesítés", "tanar" to "Minta tanár", "datum" to today().toString())), options, preview = true) },
                enabled = options.enabled && allowed) { Text("Próbaértesítés", maxLines = 1) }
            OutlinedButton(shape = CircleShape, modifier = Modifier.weight(1f), onClick = { context.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)) }) { Text("Android-beállítások", maxLines = 1) }
        }
    }
    editing?.let { kind ->
        var title by remember(kind) { mutableStateOf(options.title(kind)) }
        var body by remember(kind) { mutableStateOf(options.message(kind)) }
        SettingsDialog(Icons.Outlined.Notifications, kind.label, { editing = null }, "Mentés", {
            vm.configureNotifications(options.copy(titles = options.titles + (kind to title.trim()), messages = options.messages + (kind to body.trim())))
            editing = null
        }, confirmEnabled = title.isNotBlank() && body.isNotBlank()) {
            OutlinedTextField(title, { title = it.take(120) }, label = { Text("Cím") }, modifier = Modifier.fillMaxWidth(), shape = MaterialTheme.shapes.medium)
            OutlinedTextField(body, { body = it.take(500) }, label = { Text("Üzenet") }, minLines = 3, modifier = Modifier.fillMaxWidth(), shape = MaterialTheme.shapes.medium)
            Text("Változók: {tantargy}, {datum}, {tema}" + if (kind in setOf(SchoolEventKind.Grade, SchoolEventKind.BadGrade))
                ", {jegy}, {tanar}" else if (kind == SchoolEventKind.LoggedLesson) ", {tanar}" else if (kind == SchoolEventKind.Message) ", {felado}, {targy}" else ", {feladat}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            TextButton(onClick = { title = kind.defaultTitle; body = kind.defaultMessage }) { Text("Alapértelmezett szöveg") }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun LiveLessonSettings(vm: GrafitViewModel) {
    val options = vm.notificationOptions
    var editing by remember { mutableStateOf(false) }
    SettingsGroup {
        SettingToggle("Visszaszámlálás a tanóra végéig", options.liveLesson, "Az elmentett órarend alapján, a háttérben is") {
            vm.configureNotifications(options.copy(liveLesson = it))
        }
        SettingToggle("Élő állapotsávjelzés", options.livePromoted, "Android 16-tól", enabled = options.liveLesson) {
            vm.configureNotifications(options.copy(livePromoted = it))
        }
        SettingToggle("Óra előrehaladása", options.liveProgress, enabled = options.liveLesson) {
            vm.configureNotifications(options.copy(liveProgress = it))
        }
    }
    if (options.liveLesson && !options.enabled) Text("A működéshez kapcsold be az iskolai értesítéseket is.",
        color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
    SettingsLabel("Megjelenés")
    SettingsGroup {
        Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
            SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                listOf("Monokróm", "Kék", "Zöld").forEachIndexed { index, label ->
                    SegmentedButton(selected = options.liveColor == index, onClick = { vm.configureNotifications(options.copy(liveColor = index)) },
                        shape = SegmentedButtonDefaults.itemShape(index, 3)) { Text(label) }
                }
            }
        }
        SettingsLink("Élő értesítés szövege", options.liveTitle, Icons.Outlined.Edit) { editing = true }
    }
    SettingsHint("Régebbi Androidon csendes, folyamatos értesítés látszik. Az energiatakarékosság késleltetheti az órakezdési jelzést.")
    if (editing) {
        var title by remember { mutableStateOf(options.liveTitle) }
        var message by remember { mutableStateOf(options.liveMessage) }
        SettingsDialog(Icons.Outlined.Timer, "Tanóra visszaszámlálása", { editing = false }, "Mentés", {
            vm.configureNotifications(options.copy(liveTitle = title.trim(), liveMessage = message.trim()))
            editing = false
        }, confirmEnabled = title.isNotBlank()) {
            OutlinedTextField(title, { title = it.take(120) }, label = { Text("Cím") }, modifier = Modifier.fillMaxWidth(), shape = MaterialTheme.shapes.medium)
            OutlinedTextField(message, { message = it.take(500) }, label = { Text("Üzenet") }, minLines = 2, modifier = Modifier.fillMaxWidth(), shape = MaterialTheme.shapes.medium)
            Text("Változók: {tantargy}, {tanar}, {terem}, {tema}, {veg}. A hátralévő időt az Android külön, folyamatosan frissíti.",
                style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            TextButton(onClick = { title = "{tantargy}"; message = "{terem} · {tanar}" }) { Text("Alapértelmezett szöveg") }
        }
    }
}

@Composable
internal fun NotificationToggle(title: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f))
        FirkaSwitch(label = title, checked = checked, onCheckedChange = onChange)
    }
}
