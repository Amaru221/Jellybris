package xyz.luan.audioplayers.source

import android.media.MediaPlayer
import xyz.luan.audioplayers.player.SoundPoolPlayer
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.URI
import java.net.URL

data class UrlSource(
    val url: String,
    val isLocal: Boolean,
) : Source {
    override fun setForMediaPlayer(mediaPlayer: MediaPlayer) {
        // Local files inside the app's private storage cannot always be opened
        // by the MediaPlayer service by path (MEDIA_ERROR_SYSTEM / what=1 on
        // Android). Passing an open FileDescriptor lets the app open the file
        // with its own permissions and works for large .m4b audiobooks too.
        if (isLocal) {
            val path = url.removePrefix("file://")
            val file = File(path)
            if (file.isFile) {
                FileInputStream(file).use { stream ->
                    mediaPlayer.setDataSource(stream.fd)
                }
                return
            }
        }
        mediaPlayer.setDataSource(url)
    }

    override fun setForSoundPool(soundPoolPlayer: SoundPoolPlayer) {
        soundPoolPlayer.release()
        soundPoolPlayer.urlSource = this
    }

    fun getAudioPathForSoundPool(): String {
        if (isLocal) {
            return url.removePrefix("file://")
        }

        return loadTempFileFromNetwork().absolutePath
    }

    private fun loadTempFileFromNetwork(): File {
        val bytes = downloadUrl(URI.create(url).toURL())
        val tempFile = File.createTempFile("sound", "")
        FileOutputStream(tempFile).use {
            it.write(bytes)
            tempFile.deleteOnExit()
        }
        return tempFile
    }

    private fun downloadUrl(url: URL): ByteArray {
        val outputStream = ByteArrayOutputStream()
        url.openStream().use { stream ->
            val chunk = ByteArray(4096)
            while (true) {
                val bytesRead = stream.read(chunk).takeIf { it > 0 } ?: break
                outputStream.write(chunk, 0, bytesRead)
            }
        }
        return outputStream.toByteArray()
    }
}
