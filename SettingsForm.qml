import QtQuick
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// The arXiv settings form (category, interests, authors, limits, AI backend,
// Save). Shared by the bar popup (inline, inside View.qml) and the hub card's
// own pop-out window (SettingsWindow.qml). `backend` (Backend.qml) supplies
// the current values and runs the save/check scripts.
Column {
  id: form

  required property var backend
  property color fg: Commons.Color.popups.text
  property string ff: Style.font.family

  width: parent ? parent.width : 0
  spacing: Style.space(8)

  // Copies the saved values into the fields. Call each time the form opens.
  // The fields are permanently readOnly and edited through editKey(). Qt
  // connects every writable TextInput to the clipboard's dataChanged signal
  // and reads the full clipboard text on each change (q_canPasteChanged), so
  // a hostile clipboard producer could stall the shell while any writable
  // field exists, focused or not. A readOnly TextInput skips that read.
  // Typing, Backspace/Delete and cursor movement are handled here; there is
  // no paste (that is the very read being avoided).
  function editKey(f, event) {
    var k = event.key
    if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
      return
    var p = f.cursorPosition
    if (k === Qt.Key_Backspace) {
      if (p > 0) f.remove(p - 1, p)
    } else if (k === Qt.Key_Delete) {
      f.remove(p, p + 1)
    } else if (k === Qt.Key_Left) {
      f.cursorPosition = Math.max(0, p - 1)
    } else if (k === Qt.Key_Right) {
      f.cursorPosition = Math.min(f.length, p + 1)
    } else if (k === Qt.Key_Home) {
      f.cursorPosition = 0
    } else if (k === Qt.Key_End) {
      f.cursorPosition = f.length
    } else if (event.text.length > 0 && event.text.charCodeAt(0) >= 32
               && event.text.charCodeAt(0) !== 127) {
      f.insert(p, event.text)
    } else {
      return
    }
    event.accepted = true
  }

  function load() {
    categoryField.text = backend.category
    interestsField.text = backend.interestAreas.join(", ")
    authorsField.text = backend.watchedAuthors.join(", ")
    maxAreaField.text = String(backend.maxAreaMatches)
    maxWatchedField.text = String(backend.maxWatchedMatches)
    maxWatchedPerAuthorField.text = backend.maxWatchedPerAuthor !== null ? String(backend.maxWatchedPerAuthor) : ""
    pollTimeField.text = backend.pollTime
    aiBackendDropdown.value = backend.aiBackend
    codexModelField.text = backend.codexModel
    backend.saveStatus = ""
  }

  Text {
    textFormat: Text.PlainText
    text: "arXiv category (e.g. quant-ph, cs.CR, cs.LG — matches https://arxiv.org/list/<category>/new)"
    color: Qt.darker(form.fg, 1.3)
    font.family: form.ff
    font.pixelSize: Style.font.caption
    width: parent.width
    wrapMode: Text.WordWrap
  }
  TextField {
    id: categoryField
    readOnly: true  // see editKey()
    Keys.onPressed: function(event) { form.editKey(categoryField, event) }
    width: parent.width
    placeholderText: "quant-ph"
  }

  Text {
    textFormat: Text.PlainText
    text: "Interest areas (comma-separated) — Claude ranks new papers against these"
    color: Qt.darker(form.fg, 1.3)
    font.family: form.ff
    font.pixelSize: Style.font.caption
    width: parent.width
    wrapMode: Text.WordWrap
  }
  TextField {
    id: interestsField
    readOnly: true  // see editKey()
    Keys.onPressed: function(event) { form.editKey(interestsField, event) }
    width: parent.width
    placeholderText: "e.g. QKD, quantum networking"
  }

  Text {
    textFormat: Text.PlainText
    text: "Watched authors (comma-separated) — their new papers always show up on the right"
    color: Qt.darker(form.fg, 1.3)
    font.family: form.ff
    font.pixelSize: Style.font.caption
    width: parent.width
    wrapMode: Text.WordWrap
  }
  TextField {
    id: authorsField
    readOnly: true  // see editKey()
    Keys.onPressed: function(event) { form.editKey(authorsField, event) }
    width: parent.width
    placeholderText: "e.g. Stefano Pirandola, John Preskill"
  }

  Row {
    spacing: Style.space(8)

    Button {
      text: backend.checkingAuthors ? "Checking…" : "Check authors"
      foreground: form.fg
      enabled: !backend.checkingAuthors && authorsField.text.trim() !== ""
      onClicked: {
        backend.checkingAuthors = true
        backend.run(backend.pluginDir + "bin/check-authors.py --authors "
          + backend.shQuote(authorsField.text) + " --category " + backend.shQuote(categoryField.text || "quant-ph"))
      }
    }
  }

  Text {
    textFormat: Text.PlainText
    visible: backend.checkingAuthors
    text: "Querying arXiv per author (a few seconds each, be patient)…"
    color: Qt.darker(form.fg, 1.4)
    font.family: form.ff
    font.pixelSize: Style.font.caption
    font.italic: true
  }

  Column {
    width: parent.width
    spacing: Style.space(6)
    visible: !backend.checkingAuthors && backend.authorCheckResults.length > 0

    Repeater {
      model: backend.authorCheckResults

      Column {
        required property var modelData
        width: parent.width
        spacing: Style.space(1)

        Text {
          textFormat: Text.PlainText
          text: (modelData.found ? "✓ " : "✗ ") + modelData.name
            + (modelData.found
              ? " — " + modelData.total_count + " paper(s) in " + backend.category
                + (modelData.cached
                  ? " (already verified — skipped re-checking)"
                  : (modelData.recent && modelData.recent.length > 0 ? ", " + modelData.recent.length + " in the last 30 days" : ", none in the last 30 days"))
              : " — no papers found in " + backend.category + ". Check spelling (arXiv wants \"Firstname Lastname\") or that they publish in this category.")
          color: modelData.found ? Qt.darker(form.fg, 1.2) : Commons.Color.urgent
          font.family: form.ff
          font.pixelSize: Style.font.caption
          width: parent.width
          wrapMode: Text.WordWrap
        }
      }
    }
  }

  Row {
    width: parent.width
    spacing: Style.space(12)

    Column {
      width: (parent.width - Style.space(36)) / 4
      spacing: Style.space(4)
      Text {
        textFormat: Text.PlainText
        text: "Max relevant"
        color: Qt.darker(form.fg, 1.3)
        font.family: form.ff
        font.pixelSize: Style.font.caption
      }
      TextField {
        id: maxAreaField
        readOnly: true  // see editKey()
        Keys.onPressed: function(event) { form.editKey(maxAreaField, event) }
        width: parent.width
        placeholderText: "3"
        validator: IntValidator { bottom: 0; top: 20 }
      }
    }

    Column {
      width: (parent.width - Style.space(36)) / 4
      spacing: Style.space(4)
      Text {
        textFormat: Text.PlainText
        text: "Max watched"
        color: Qt.darker(form.fg, 1.3)
        font.family: form.ff
        font.pixelSize: Style.font.caption
      }
      TextField {
        id: maxWatchedField
        readOnly: true  // see editKey()
        Keys.onPressed: function(event) { form.editKey(maxWatchedField, event) }
        width: parent.width
        placeholderText: "3"
        validator: IntValidator { bottom: 0; top: 20 }
      }
    }

    Column {
      width: (parent.width - Style.space(36)) / 4
      spacing: Style.space(4)
      Text {
        textFormat: Text.PlainText
        text: "Per author (blank = no cap)"
        color: Qt.darker(form.fg, 1.3)
        font.family: form.ff
        font.pixelSize: Style.font.caption
        wrapMode: Text.Wrap
      }
      TextField {
        id: maxWatchedPerAuthorField
        readOnly: true  // see editKey()
        Keys.onPressed: function(event) { form.editKey(maxWatchedPerAuthorField, event) }
        width: parent.width
        placeholderText: "no cap"
        validator: IntValidator { bottom: 1; top: 20 }
      }
    }

    Column {
      width: (parent.width - Style.space(36)) / 4
      spacing: Style.space(4)
      Text {
        textFormat: Text.PlainText
        text: "Scan time (24h)"
        color: Qt.darker(form.fg, 1.3)
        font.family: form.ff
        font.pixelSize: Style.font.caption
      }
      TextField {
        id: pollTimeField
        readOnly: true  // see editKey()
        Keys.onPressed: function(event) { form.editKey(pollTimeField, event) }
        width: parent.width
        placeholderText: "07:00"
      }
    }
  }

  Row {
    width: parent.width
    spacing: Style.space(12)

    Column {
      width: (parent.width - Style.space(12)) / 2
      spacing: Style.space(4)
      Dropdown {
        id: aiBackendDropdown
        width: parent.width
        label: "AI backend"
        foreground: form.fg
        options: [
          { value: "auto", label: "Auto (first signed-in agent found)" },
          { value: "claude", label: "Claude Code" },
          { value: "codex", label: "Codex" }
        ]
      }
    }

    Column {
      width: (parent.width - Style.space(12)) / 2
      spacing: Style.space(4)
      Text {
        textFormat: Text.PlainText
        text: "Codex model (blank = codex's default)"
        color: Qt.darker(form.fg, 1.3)
        font.family: form.ff
        font.pixelSize: Style.font.caption
        wrapMode: Text.Wrap
      }
      TextField {
        id: codexModelField
        readOnly: true  // see editKey()
        Keys.onPressed: function(event) { form.editKey(codexModelField, event) }
        width: parent.width
        placeholderText: "e.g. openai/gpt-5-codex"
      }
    }
  }

  Row {
    spacing: Style.space(8)

    Button {
      text: "Save"
      foreground: form.fg
      onClicked: {
        {
          var cmd = backend.pluginDir + "bin/save-settings.sh"
            + " --category " + backend.shQuote(categoryField.text)
            + " --interests " + backend.shQuote(interestsField.text)
            + " --authors " + backend.shQuote(authorsField.text)
            + " --max-area " + backend.shQuote(maxAreaField.text || "3")
            + " --max-watched " + backend.shQuote(maxWatchedField.text || "3")
            + " --max-watched-per-author " + backend.shQuote(maxWatchedPerAuthorField.text)
            + " --poll-time " + backend.shQuote(pollTimeField.text || "07:00")
            + " --ai-backend " + backend.shQuote(aiBackendDropdown.value || "auto")
            + " --codex-model " + backend.shQuote(codexModelField.text)
          backend.run(cmd)
        }
        backend.saveStatus = "Saved — applies on the next scan (scan time takes effect immediately)."
      }
    }
  }

  Text {
    visible: backend.saveStatus !== ""
    textFormat: Text.PlainText
    text: backend.saveStatus
    color: Qt.darker(form.fg, 1.3)
    font.family: form.ff
    font.pixelSize: Style.font.caption
    width: parent.width
    wrapMode: Text.WordWrap
  }
}
