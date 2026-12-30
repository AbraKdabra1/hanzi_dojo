package com.abrakdabra.hanzidojo

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.net.Uri
import android.os.Build
import java.io.File
import java.security.MessageDigest

/**
 * Instalar la versión nueva que bajó la app (lib/helpers/instalador.dart).
 *
 * El APK está en la caché de la app: "….apk.parte" mientras baja y "….apk"
 * cuando ya se comprobó, así que un ".apk" ahí siempre es el oficial. Se borra
 * al terminar de actualizar (ReceptorArranque).
 *
 * Quien instala es Android, que siempre pide confirmar.
 */
object Instalador {
    /** Carpeta en la caché; ProveedorArchivos la entrega al instalador. */
    const val CARPETA = "actualizacion"

    private fun carpeta(contexto: Context) = File(contexto.cacheDir, CARPETA)

    /** null si [nombre] no es un nombre simple de APK. */
    private fun listo(contexto: Context, nombre: String?): File? =
        if (nombre != null && Regex("[A-Za-z0-9._-]+\\.apk").matches(nombre)) File(carpeta(contexto), nombre) else null

    private fun parte(listo: File) = File(listo.path + ".parte")

    /**
     * Dónde guardar [nombre] mientras baja y si ya está bajado y comprobado.
     * Quita lo que haya de otras versiones.
     */
    fun preparar(contexto: Context, nombre: String?): Map<String, Any>? {
        val listo = listo(contexto, nombre) ?: return null
        val parte = parte(listo)
        val carpeta = carpeta(contexto)
        carpeta.mkdirs()
        if (!carpeta.isDirectory) return null
        carpeta.listFiles()?.filter { it != listo && it != parte }?.forEach { it.delete() }
        return mapOf("ruta" to parte.path, "lista" to listo.exists())
    }

    /**
     * ¿Lo bajado es el APK oficial? Su huella tiene que ser [sha256] y venir
     * firmado con la misma llave que la app instalada. Si no, lo borra.
     * Tarda: no se llama desde el hilo de la interfaz.
     */
    fun comprobar(contexto: Context, nombre: String?, sha256: String?): Boolean {
        val listo = listo(contexto, nombre) ?: return false
        val parte = parte(listo)
        val bien = parte.exists() && huella(parte).equals(sha256, ignoreCase = true) && mismaApp(contexto, parte)
        if (bien) return parte.renameTo(listo)
        parte.delete()
        return false
    }

    private fun huella(archivo: File): String {
        val resumen = MessageDigest.getInstance("SHA-256")
        archivo.inputStream().use { entrada ->
            val trozo = ByteArray(64 * 1024)
            while (true) {
                val n = entrada.read(trozo)
                if (n < 0) break
                resumen.update(trozo, 0, n)
            }
        }
        return resumen.digest().joinToString("") { "%02x".format(it) }
    }

    @Suppress("DEPRECATION")
    private fun mismaApp(contexto: Context, apk: File): Boolean {
        val pm = contexto.packageManager
        // GET_SIGNATURES y no GET_SIGNING_CERTIFICATES: con un archivo, varios
        // Android devuelven vacío el segundo.
        val nueva = pm.getPackageArchiveInfo(apk.path, PackageManager.GET_SIGNATURES) ?: return false
        if (nueva.packageName != contexto.packageName) return false
        val firmas = nueva.signatures.conjunto()
        val actuales = pm.getPackageInfo(contexto.packageName, PackageManager.GET_SIGNATURES).signatures.conjunto()
        // Si el teléfono no dice la firma, decide el instalador: Android nunca
        // actualiza una app con otra llave.
        return firmas.isEmpty() || actuales.isEmpty() || firmas == actuales
    }

    private fun Array<Signature>?.conjunto(): Set<Signature> = this?.toSet() ?: emptySet()

    /** ¿Android deja que esta app abra el instalador? (se pregunta desde Android 8). */
    fun tienePermiso(contexto: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || contexto.packageManager.canRequestPackageInstalls()

    /** Abre el instalador: "abierto", "sinPermiso" o "noEsta" (la caché se vació). */
    fun instalar(actividad: Activity, nombre: String?): String {
        val listo = listo(actividad, nombre)
        if (listo == null || !listo.exists()) return "noEsta"
        if (!tienePermiso(actividad)) return "sinPermiso"
        val uri = Uri.parse("content://${actividad.packageName}.archivos/$CARPETA/${listo.name}")
        actividad.startActivity(
            Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            },
        )
        return "abierto"
    }

    fun borrar(contexto: Context): Boolean = carpeta(contexto).deleteRecursively()
}
