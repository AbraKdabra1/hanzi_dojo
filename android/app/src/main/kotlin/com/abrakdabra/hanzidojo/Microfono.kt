package com.abrakdabra.hanzidojo

import android.annotation.SuppressLint
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import java.io.ByteArrayOutputStream
import kotlin.math.abs
import kotlin.math.max

/**
 * Grabar la voz para compararla con la nativa (lib/plataforma/microfono.dart).
 *
 * Lo grabado está solo en la memoria: se entrega a la app y aquí se olvida. No
 * se escribe en ningún archivo ni se manda a ningún lado.
 *
 * Se graba como para reconocer voz (sin que el teléfono suba o baje el volumen
 * por su cuenta) a 16,000 muestras por segundo; si el teléfono no puede, a
 * 44,100, que todos pueden.
 */
class Microfono {
    private var grabadora: AudioRecord? = null
    private var hilo: Thread? = null
    private var sonido = ByteArrayOutputStream()
    private var tasa = 0

    @Volatile private var grabando = false

    /** Lo más fuerte que se ha oído desde la última vez que se preguntó. */
    @Volatile private var pico = 0

    private var reproductor: AudioTrack? = null

    /** Abre el micrófono (el permiso ya está dado). false si no se pudo. */
    @SuppressLint("MissingPermission")
    fun empezar(maximoMs: Int): Boolean {
        cancelar()
        for (fuente in intArrayOf(MediaRecorder.AudioSource.VOICE_RECOGNITION, MediaRecorder.AudioSource.MIC)) {
            for (intento in intArrayOf(16000, 44100)) {
                val minimo = AudioRecord.getMinBufferSize(intento, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
                if (minimo <= 0) continue
                val nueva = try {
                    AudioRecord(fuente, intento, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, max(minimo, intento / 2))
                } catch (e: IllegalArgumentException) {
                    continue
                }
                if (nueva.state != AudioRecord.STATE_INITIALIZED) {
                    nueva.release()
                    continue
                }
                nueva.startRecording()
                if (nueva.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                    nueva.release()
                    continue
                }
                grabadora = nueva
                tasa = intento
                leer(nueva, intento / 1000 * 2 * maximoMs)
                return true
            }
        }
        return false
    }

    private fun leer(de: AudioRecord, topeBytes: Int) {
        val salida = ByteArrayOutputStream()
        sonido = salida
        pico = 0
        grabando = true
        hilo = Thread({
            val muestras = ShortArray(800)
            while (grabando) {
                val n = de.read(muestras, 0, muestras.size)
                if (n < 0) break
                var fuerte = 0
                for (i in 0 until n) {
                    val v = muestras[i].toInt()
                    fuerte = max(fuerte, abs(v))
                    if (salida.size() < topeBytes) {
                        salida.write(v and 0xFF)
                        salida.write((v shr 8) and 0xFF)
                    }
                }
                pico = max(pico, fuerte)
            }
        }, "microfono").apply { start() }
    }

    fun nivel(): Double {
        val v = pico / 32768.0
        pico = 0
        return v
    }

    /** Lo que se grabó (16 bits, una pista) y a cuántas muestras por segundo. */
    fun terminar(): Map<String, Any>? {
        if (grabadora == null) return null
        soltar()
        val datos = sonido.toByteArray()
        sonido = ByteArrayOutputStream()
        return mapOf("pcm" to datos, "tasa" to tasa)
    }

    fun cancelar() {
        soltar()
        sonido = ByteArrayOutputStream()
    }

    private fun soltar() {
        grabando = false
        val de = grabadora ?: return
        grabadora = null
        try {
            de.stop()
        } catch (e: IllegalStateException) {
            // Ya estaba detenida.
        }
        hilo?.join(500)
        hilo = null
        de.release()
    }

    fun tocar(pcm: ByteArray, tasa: Int) {
        callar()
        if (pcm.isEmpty()) return
        val nuevo = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(tasa)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build(),
            )
            .setTransferMode(AudioTrack.MODE_STATIC)
            .setBufferSizeInBytes(pcm.size)
            .build()
        nuevo.write(pcm, 0, pcm.size)
        nuevo.play()
        reproductor = nuevo
    }

    fun callar() {
        reproductor?.release()
        reproductor = null
    }

    /** Al salir de la app: ni el micrófono ni la bocina se quedan tomados. */
    fun cerrar() {
        cancelar()
        callar()
    }
}
