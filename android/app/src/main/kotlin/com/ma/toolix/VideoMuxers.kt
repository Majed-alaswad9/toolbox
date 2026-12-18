package com.ma.toolix

import android.media.MediaCodecList
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.Metadata
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.muxer.Muxer
import androidx.media3.muxer.MuxerException
import androidx.media3.muxer.SeekableMuxerOutput
import androidx.media3.muxer.WebmMuxer
import com.google.common.collect.ImmutableList
import java.io.IOException

@UnstableApi
internal object VideoMuxers {
    private val encoders by lazy {
        MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
            .filter { it.isEncoder }.flatMap { it.supportedTypes.asList() }.toSet()
    }

    fun formats(audio: Boolean) = buildList {
        add("mp4")
        if (MimeTypes.VIDEO_VP8 in encoders && (!audio || MimeTypes.AUDIO_OPUS in encoders)) {
            add("webm")
        }
    }

    val webm = object : Muxer.Factory {
        override fun getSupportedSampleMimeTypes(trackType: Int): ImmutableList<String> =
            when (trackType) {
                C.TRACK_TYPE_VIDEO -> ImmutableList.of(MimeTypes.VIDEO_VP8)
                C.TRACK_TYPE_AUDIO -> ImmutableList.of(MimeTypes.AUDIO_OPUS)
                else -> ImmutableList.of()
            }

        override fun create(path: String): Muxer {
            val muxer = try {
                WebmMuxer.Builder(SeekableMuxerOutput.of(path)).build()
            } catch (e: IOException) {
                throw MuxerException("Cannot create WebM output", e)
            }
            return object : Muxer by muxer {
                // Media3 1.9 requires a language even on untagged video tracks.
                override fun addTrack(format: Format): Int = muxer.addTrack(
                    if (format.language != null) format else format.buildUpon().setLanguage("und").build()
                )

                // WebM does not accept MP4 metadata. Portrait is encoded in the pixels.
                override fun addMetadataEntry(entry: Metadata.Entry) = Unit
            }
        }
    }
}
