package hu.grafit.ui

import android.text.Html
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.Reply
import androidx.compose.material.icons.automirrored.outlined.Send
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import hu.grafit.data.*

private fun messageText(value: String) = Html.fromHtml(value, Html.FROM_HTML_MODE_COMPACT).toString().trim()

@Composable
internal fun MessagesScreen(vm: GrafitViewModel) {
    var folder by rememberSaveable { mutableStateOf(false) }
    var search by rememberSaveable { mutableStateOf("") }
    var composing by rememberSaveable { mutableStateOf(false) }
    var reply by remember { mutableStateOf<MessageDraft?>(null) }
    LaunchedEffect(vm.activeAccount) { if (!vm.demo) vm.refreshMailbox() }
    if (composing) {
        MessageComposer(vm, reply ?: vm.messageDraft, onClose = { composing = false; reply = null }, onSent = { composing = false; reply = null; folder = true }, onCheckSent = { composing = false; reply = null; folder = true; vm.closeMessage(); vm.refreshMailbox(clearPending = true) })
        return
    }
    val message = vm.openedMessage
    DisposableEffect(message != null) {
        vm.messageBackHandler = if (message != null) ({ vm.closeMessage() }) else null
        onDispose { vm.messageBackHandler = null }
    }
    BackHandler(message != null) { vm.closeMessage() }
    Column(Modifier.fillMaxSize()) {
        MessageStatus(vm)
        if (vm.demo) {
            ToolEmpty(Icons.Outlined.MailOutline, "Az üzenetekhez jelentkezz be valódi KRÉTA-fiókkal.")
            return@Column
        }
        if (message != null) {
            ToolPage {
                item { TextButton(onClick = vm::closeMessage, enabled = !vm.messageBusy) { Text("Vissza az üzenetekhez") } }
                item { ToolHero(Icons.Outlined.MailOutline, message.subject.ifBlank { "Nincs tárgy" }, "${message.sender} · ${message.date.replace('T', ' ').take(16)}") }
                item { ToolCard {
                    if (message.recipients.isNotEmpty()) Text("Címzettek: ${message.recipients.joinToString { it.name }}", style = MaterialTheme.typography.bodySmall)
                    if (!message.complete) Text("Az előnézet látható. A teljes üzenet betöltése szükséges.", color = MaterialTheme.colorScheme.error)
                    SelectionContainer { Text(messageText(message.text)) }
                    if (message.attachments.isNotEmpty()) {
                        HorizontalDivider()
                        Text("Mellékletek", style = MaterialTheme.typography.titleSmall)
                        message.attachments.forEach { Text(it, style = MaterialTheme.typography.bodyMedium) }
                        Text("A mellékleteket a KRÉTA webes felületén tudod letölteni.", style = MaterialTheme.typography.bodySmall)
                        val uri = androidx.compose.ui.platform.LocalUriHandler.current
                        TextButton(onClick = { uri.openUri("https://eugyintezes.e-kreta.hu/") }) { Text("KRÉTA megnyitása böngészőben") }
                    }
                } }
                if (!message.sent) item {
                    PillButton("Válasz", {
                        val recipient = vm.messageRecipients.firstOrNull { it.name == message.sender }
                        reply = MessageDraft(listOfNotNull(recipient), if (message.subject.startsWith("Re:", true)) message.subject else "Re: ${message.subject}", replyTo = message.messageId)
                        composing = true
                    }, Modifier.fillMaxWidth(), Icons.AutoMirrored.Outlined.Reply, enabled = !vm.messageBusy && message.complete)
                }
                if (!message.complete) item { OutlinedButton(onClick = { vm.openMessage(message.id) }, enabled = !vm.messageBusy, modifier = Modifier.fillMaxWidth()) { Text("Teljes üzenet betöltése") } }
            }
        } else {
            val rows = vm.mailbox.filter { it.sent == folder && (search.isBlank() || it.subject.contains(search, true) || it.sender.contains(search, true) || messageText(it.text).contains(search, true)) }
            Box(Modifier.weight(1f).fillMaxWidth()) {
            ToolPage(modifier = Modifier.padding(bottom = 80.dp), tag = "messages") {
                item { Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("Üzenetek", Modifier.weight(1f), style = MaterialTheme.typography.headlineSmall)
                    IconButton(onClick = { vm.refreshMailbox() }, enabled = !vm.messageBusy) { Icon(Icons.Outlined.Refresh, "Üzenetek frissítése") }
                } }
                item { OutlinedTextField(search, { search = it.take(150) }, label = { Text("Keresés az üzenetekben") }, leadingIcon = { Icon(Icons.Outlined.Search, null) }, singleLine = true, modifier = Modifier.fillMaxWidth(), shape = CircleShape) }
                item { SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                    listOf("Beérkezett", "Elküldött").forEachIndexed { index, text ->
                        SegmentedButton(folder == (index == 1), { folder = index == 1; if (folder && vm.messageSendUncertain) vm.refreshMailbox(clearPending = true) }, shape = SegmentedButtonDefaults.itemShape(index, 2)) { Text(text) }
                    }
                } }
                if (rows.isEmpty()) item { ToolEmpty(Icons.Outlined.MailOutline, if (search.isNotBlank()) "Nincs találat." else if (vm.messageBusy) "Üzenetek betöltése…" else "Nincs letöltött üzenet ebben a mappában.") }
                items(rows, key = { it.id }) { row ->
                    ToolListItem(row.subject.ifBlank { "Nincs tárgy" }, "${row.sender} · ${row.date.replace('T', ' ').take(16)}", Icons.Outlined.MailOutline,
                        onClick = { if (!vm.messageBusy) vm.openMessage(row.id) }, supporting = {
                            Text(messageText(row.text).take(160), maxLines = 2, style = MaterialTheme.typography.bodySmall)
                            if (!row.read && !row.sent) Text("Új", color = MaterialTheme.colorScheme.primary, fontWeight = FontWeight.SemiBold)
                            if (row.attachments.isNotEmpty()) Text("${row.attachments.size} melléklet", style = MaterialTheme.typography.labelSmall)
                        })
                }
            }
            ExtendedFloatingActionButton(onClick = { if (!vm.messageBusy) { reply = null; composing = true } },
                modifier = Modifier.align(Alignment.BottomEnd).padding(16.dp), shape = CircleShape,
                icon = { Icon(Icons.Outlined.Edit, null) }, text = { Text("Új üzenet") })
            }
        }
    }
}

@Composable
private fun MessageStatus(vm: GrafitViewModel) {
    Box(Modifier.fillMaxWidth().height(4.dp)) { if (vm.messageBusy) LinearProgressIndicator(Modifier.fillMaxSize()) }
    vm.messageError?.let { Text(it, Modifier.fillMaxWidth().padding(16.dp), color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall) }
    vm.messageNotice?.let { Text(it, Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp), style = MaterialTheme.typography.bodySmall) }
}

@Composable
private fun MessageComposer(vm: GrafitViewModel, initial: MessageDraft, onClose: () -> Unit, onSent: () -> Unit, onCheckSent: () -> Unit) {
    var draft by remember(vm.activeAccount, initial) { mutableStateOf(initial) }
    var picker by remember { mutableStateOf(false) }
    var query by rememberSaveable { mutableStateOf("") }
    var confirming by remember { mutableStateOf(false) }
    var leaving by remember { mutableStateOf(false) }
    var delivered by remember { mutableStateOf(false) }
    var discardChanges by remember { mutableStateOf(false) }
    val account = vm.activeAccount
    val latestDraft by rememberUpdatedState(draft)
    DisposableEffect(account) {
        vm.messageBackHandler = { if (!vm.messageBusy) leaving = true }
        onDispose {
            vm.messageBackHandler = null
            if (!delivered && !discardChanges && vm.activeAccount == account) vm.saveMessageDraft(latestDraft, announce = false)
        }
    }
    LaunchedEffect(vm.activeAccount) { vm.prepareMessageComposer() }
    // Resolve a reply by the server's teacher directory, never by an invented recipient ID.
    LaunchedEffect(vm.messageRecipients) {
        if (draft.replyTo != null && draft.recipients.isEmpty()) {
            vm.openedMessage?.sender?.let { sender -> vm.messageRecipients.firstOrNull { it.name == sender }?.let { draft = draft.copy(recipients = listOf(it)) } }
        }
    }
    BackHandler { if (!vm.messageBusy) leaving = true }
    Column(Modifier.fillMaxSize()) {
        MessageStatus(vm)
        Column(Modifier.fillMaxSize().imePadding().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Text("Új üzenet", style = MaterialTheme.typography.headlineSmall)
            TextButton(onClick = { leaving = true }, enabled = !vm.messageBusy) { Text("Vissza") }
            ToolCard {
                Text("Címzett", style = MaterialTheme.typography.labelLarge)
                draft.recipients.forEach { recipient ->
                    InputChip(selected = true, onClick = { if (!vm.messageBusy) draft = draft.copy(recipients = draft.recipients - recipient) }, label = { Text(recipient.name) }, trailingIcon = { Icon(Icons.Outlined.Close, "Címzett eltávolítása", Modifier.size(16.dp)) })
                }
                OutlinedButton(onClick = { picker = true }, modifier = Modifier.fillMaxWidth(), shape = CircleShape, enabled = !vm.messageBusy) { Text("Tanár kiválasztása") }
                if (vm.messageLimits?.oneRecipient == true) Text("A KRÉTA egy címzettet enged.", style = MaterialTheme.typography.bodySmall)
                vm.messageLimits?.remaining?.let { Text("Ma még $it üzenet küldhető.", style = MaterialTheme.typography.bodySmall) }
            }
            if (vm.messageLimits == null && !vm.messageBusy) OutlinedButton(onClick = vm::prepareMessageComposer, modifier = Modifier.fillMaxWidth()) { Text("Címzettek és küldési feltételek betöltése") }
            OutlinedTextField(draft.subject, { draft = draft.copy(subject = it.take(250)) }, label = { Text("Tárgy") }, modifier = Modifier.fillMaxWidth(), enabled = !vm.messageBusy, shape = MaterialTheme.shapes.large)
            OutlinedTextField(draft.text, { draft = draft.copy(text = it.take(20000)) }, label = { Text("Üzenet") }, modifier = Modifier.fillMaxWidth().heightIn(min = 220.dp), minLines = 8, enabled = !vm.messageBusy, shape = MaterialTheme.shapes.large)
            ToolNote("Küldés előtt ellenőrizd a címzettet. Az üzenet a valódi KRÉTA-fiókodból kerül elküldésre.")
            if (vm.messageSendUncertain) {
                Text("Az előző küldés állapota bizonytalan. Előbb ellenőrizd az Elküldött mappát; a piszkozat megmaradt.", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.error)
                OutlinedButton(onClick = onCheckSent, modifier = Modifier.fillMaxWidth()) { Text("Elküldött üzenetek ellenőrzése") }
            }
            PillButton("Küldés", { confirming = true }, Modifier.fillMaxWidth(), Icons.AutoMirrored.Outlined.Send,
                enabled = !vm.messageBusy && !vm.messageSendUncertain && vm.messageLimits != null && runCatching { draft.payload(vm.messageLimits!!) }.isSuccess)
            OutlinedButton(onClick = { vm.saveMessageDraft(draft) }, modifier = Modifier.fillMaxWidth(), shape = CircleShape, enabled = !vm.messageBusy) { Text("Piszkozat mentése") }
        }
    }
    if (confirming) AlertDialog(onDismissRequest = { confirming = false }, title = { Text("Elküldöd az üzenetet?") }, text = {
        Text("Címzett: ${draft.recipients.joinToString { it.name }}\nTárgy: ${draft.subject}")
    }, confirmButton = { TextButton(onClick = { confirming = false; vm.sendMessage(draft) { delivered = true; onSent() } }, enabled = !vm.messageBusy) { Text("Küldés") } },
        dismissButton = { TextButton(onClick = { confirming = false }) { Text("Mégse") } })
    if (leaving) AlertDialog(onDismissRequest = { leaving = false }, title = { Text("Piszkozat mentése?") }, text = { Text("A szöveget titkosítva, ehhez a fiókhoz mentjük a készüléken.") },
        confirmButton = { TextButton(onClick = { vm.saveMessageDraft(draft) { leaving = false; onClose() } }) { Text("Mentés és bezárás") } },
        dismissButton = { TextButton(onClick = { discardChanges = true; leaving = false; onClose() }) { Text("Bezárás mentés nélkül") } })
    if (picker) AlertDialog(onDismissRequest = { picker = false }, title = { Text("Tanár kiválasztása") }, text = {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            OutlinedTextField(query, { query = it.take(100) }, label = { Text("Név keresése") }, singleLine = true)
            androidx.compose.foundation.lazy.LazyColumn(Modifier.heightIn(max = 320.dp)) {
                val matches = vm.messageRecipients.filter { it.name.contains(query, true) }
                if (matches.isEmpty()) item { Text("Nincs elérhető címzett. Próbáld újra a betöltést.") }
                items(matches, key = { it.key }) { recipient ->
                    TextButton(onClick = {
                        draft = draft.copy(recipients = if (vm.messageLimits?.oneRecipient == true) listOf(recipient) else (draft.recipients + recipient).distinctBy { it.key })
                        picker = false
                    }, modifier = Modifier.fillMaxWidth()) { Text(recipient.name, Modifier.fillMaxWidth()) }
                }
            }
        }
    }, confirmButton = { TextButton(onClick = { picker = false }) { Text("Bezárás") } })
}
