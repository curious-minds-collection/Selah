package app.selah

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.toArgb
import androidx.core.content.FileProvider
import java.io.File

object ShareInfo {
    /** Store link appended to shares. Leave empty until the app is live so no dead link goes out. */
    const val APP_LINK = ""

    fun caption(text: String, reference: String): String =
        "“$text” — $reference\n\nShared from Selah: One Daily Bible Verse" + if (APP_LINK.isNotEmpty()) "\n$APP_LINK" else ""
}

/** Draws the 4:5 verse card in the current theme and returns it as a 1080x1350 bitmap. */
fun renderShareCard(text: String, reference: String, p: Palette, art: ImageBitmap?): Bitmap {
    val w = 1080
    val h = 1350
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val c = Canvas(bmp)
    c.drawColor(p.background.toArgb())
    val margin = 100f
    val contentW = (w - 2 * margin).toInt()

    fun paint(size: Float, color: Int, face: Typeface, spacing: Float = 0f) =
        TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = size; this.color = color; typeface = face; letterSpacing = spacing }

    var size = 62f
    var verse: StaticLayout
    val artH = if (art != null) 330 else 0
    val maxVerseH = h - 2 * 90 - artH - 360
    do {
        verse = StaticLayout.Builder.obtain(text, 0, text.length, paint(size, p.text.toArgb(), Typeface.SERIF), contentW)
            .setAlignment(Layout.Alignment.ALIGN_CENTER).setLineSpacing(12f, 1f).build()
        size -= 3f
    } while (verse.height > maxVerseH && size > 24f)
    val refPaint = paint(34f, p.secondary.toArgb(), Typeface.SANS_SERIF, 0.12f)
    val ref = reference.uppercase()

    val gap = 44f
    val blockH = (if (art != null) artH + gap else 0f) + verse.height + gap + 40f + gap + 2f
    var y = (h - blockH) / 2f - 30f
    if (art != null) {
        val src = art.asAndroidBitmap()
        val dst = RectF(margin, y, w - margin, y + artH)
        val scale = maxOf(dst.width() / src.width, dst.height() / src.height)
        val sw = dst.width() / scale
        val sh = dst.height() / scale
        val l = (src.width - sw) / 2f
        val t = (src.height - sh) / 2f
        val save = c.save()
        c.clipPath(android.graphics.Path().apply { addRoundRect(dst, 36f, 36f, android.graphics.Path.Direction.CW) })
        c.drawBitmap(src, android.graphics.Rect(l.toInt(), t.toInt(), (l + sw).toInt(), (t + sh).toInt()), dst, Paint(Paint.FILTER_BITMAP_FLAG))
        c.restoreToCount(save)
        y += artH + gap
    }
    c.save(); c.translate(margin, y); verse.draw(c); c.restore()
    y += verse.height + gap + 34f
    c.drawText(ref, (w - refPaint.measureText(ref)) / 2f, y, refPaint)
    y += gap
    c.drawRect(w / 2f - 55f, y, w / 2f + 55f, y + 2f, Paint().apply { color = p.accent.copy(alpha = 0.5f).toArgb() })
    val brand = paint(36f, p.secondary.toArgb(), Typeface.SERIF, 0.28f)
    c.drawText("SELAH", (w - brand.measureText("SELAH")) / 2f, h - 90f, brand)
    return bmp
}

/** Opens the system share sheet with the verse card image plus a plain-text caption. */
fun shareVerse(context: Context, text: String, reference: String, p: Palette, art: ImageBitmap?) {
    val caption = ShareInfo.caption(text, reference)
    val send = Intent(Intent.ACTION_SEND).putExtra(Intent.EXTRA_TEXT, caption)
    runCatching {
        val dir = File(context.cacheDir, "share").apply { mkdirs() }
        val file = File(dir, "selah-verse.png")
        file.outputStream().use { renderShareCard(text, reference, p, art).compress(Bitmap.CompressFormat.PNG, 100, it) }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.share", file)
        send.setType("image/png").putExtra(Intent.EXTRA_STREAM, uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }.onFailure { send.setType("text/plain") }
    context.startActivity(Intent.createChooser(send, null))
}
