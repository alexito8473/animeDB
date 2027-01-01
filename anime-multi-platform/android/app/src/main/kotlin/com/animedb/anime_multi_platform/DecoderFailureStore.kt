package com.animedb.anime_multi_platform

import android.content.Context

/**
 * Recuerda qué decodificadores han fallado en este dispositivo.
 *
 * La lista se usa solo en selección automática: si un OMX antiguo inicializa
 * pero no pinta imagen, se evita en las siguientes reproducciones. El usuario
 * puede seguir forzando ese decodificador desde Ajustes y, si alguna vez
 * empieza a funcionar, se quita de la lista. También se puede vaciar a mano.
 */
internal object DecoderFailureStore {
    private const val PREFS_NAME = "animedb_player_decoders"
    private const val KEY_FAILED = "failed_decoders"

    fun failed(context: Context): Set<String> {
        return try {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getStringSet(KEY_FAILED, emptySet())
                ?.toSet()
                ?: emptySet()
        } catch (_: Exception) {
            emptySet()
        }
    }

    fun markFailed(context: Context, name: String?) {
        val decoder = name?.trim()?.takeIf { it.isNotEmpty() } ?: return
        try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val failed = prefs.getStringSet(KEY_FAILED, emptySet())
                ?.toMutableSet()
                ?: mutableSetOf()
            if (failed.add(decoder)) {
                prefs.edit().putStringSet(KEY_FAILED, failed).apply()
            }
        } catch (_: Exception) {
        }
    }

    fun markWorking(context: Context, name: String?) {
        val decoder = name?.trim()?.takeIf { it.isNotEmpty() } ?: return
        try {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val failed = prefs.getStringSet(KEY_FAILED, emptySet())
                ?.toMutableSet()
                ?: return
            if (failed.remove(decoder)) {
                prefs.edit().putStringSet(KEY_FAILED, failed).apply()
            }
        } catch (_: Exception) {
        }
    }

    fun clear(context: Context) {
        try {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(KEY_FAILED)
                .apply()
        } catch (_: Exception) {
        }
    }
}
