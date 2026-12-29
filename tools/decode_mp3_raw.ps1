param(
    [Parameter(Mandatory = $true)][string]$InputMp3,
    [Parameter(Mandatory = $true)][string]$OutputWav,
    [int]$SampleRate = 22050,
    [int]$Channels = 1,
    [int]$BitsPerSample = 16
)

$ErrorActionPreference = 'Stop'

$code = @"
using System;
using System.IO;
using System.Runtime.InteropServices;

public static class RawMp3Decoder {
    static readonly Guid MF_MT_MAJOR_TYPE               = new Guid("48eba18e-f8c9-4687-bf11-0a74c9f96a8f");
    static readonly Guid MF_MT_SUBTYPE                  = new Guid("f7e34c9a-42e8-4714-b74b-cb29d72c35e5");
    static readonly Guid MFMediaType_Audio              = new Guid("73647561-0000-0010-8000-00aa00389b71");
    static readonly Guid MFAudioFormat_PCM              = new Guid("00000001-0000-0010-8000-00aa00389b71");
    static readonly Guid MF_MT_AUDIO_NUM_CHANNELS       = new Guid("37e48bf5-645e-4c5b-89de-ada9e29b696a");
    static readonly Guid MF_MT_AUDIO_SAMPLES_PER_SECOND = new Guid("5faeeae7-0290-4c31-9e8a-c534f68d9dba");
    static readonly Guid MF_MT_AUDIO_BITS_PER_SAMPLE    = new Guid("f2deb57f-40fa-4764-aa33-ed4f2d1ff669");
    static readonly Guid MF_MT_AUDIO_BLOCK_ALIGNMENT    = new Guid("322de230-9eeb-43bd-ab7a-ff412251541d");
    static readonly Guid MF_MT_AUDIO_AVG_BYTES_PER_SEC  = new Guid("1aab75c8-cfef-451c-ab95-ac034b8e1731");

    const uint MF_SOURCE_READER_FIRST_AUDIO_STREAM = 0xFFFFFFFD;
    const uint MF_SOURCE_READER_ALL_STREAMS        = 0xFFFFFFFE;
    const uint MF_SOURCE_READERF_ENDOFSTREAM       = 0x00000002;
    const uint MF_VERSION                          = 0x00020070;

    [DllImport("mfplat.dll", ExactSpelling = true)]
    static extern int MFStartup(uint version, uint flags);

    [DllImport("mfplat.dll", ExactSpelling = true)]
    static extern int MFShutdown();

    [DllImport("mfplat.dll", ExactSpelling = true)]
    static extern int MFCreateMediaType(out IMFMediaType ppMFType);

    [DllImport("mfreadwrite.dll", ExactSpelling = true, CharSet = CharSet.Unicode)]
    static extern int MFCreateSourceReaderFromURL(string pwszURL, IntPtr pAttributes, out IMFSourceReader ppSourceReader);

    [ComImport, Guid("2cd2d921-c447-44a7-a13c-4adabfc247e3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMFAttributes {
        void GetItem();
        void GetItemType();
        void CompareItem();
        void Compare();
        int GetUINT32([In] ref Guid guidKey, out uint punValue);
        void GetUINT64();
        void GetDouble();
        void GetGUID();
        void GetStringLength();
        void GetString();
        void GetAllocatedString();
        void GetBlobSize();
        void GetBlob();
        void GetAllocatedBlob();
        void GetUnknown();
        void SetItem();
        void DeleteItem();
        void DeleteAllItems();
        int SetUINT32([In] ref Guid guidKey, uint unValue);
        void SetUINT64();
        void SetDouble();
        int SetGUID([In] ref Guid guidKey, [In] ref Guid guidValue);
        void SetString();
        void SetBlob();
        void SetUnknown();
        void LockStore();
        void UnlockStore();
        void GetCount();
        void GetItemByIndex();
        void CopyAllItems();
    }

    [ComImport, Guid("44ae0fa8-ea31-4109-8d2e-4cae4997c555"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMFMediaType {
        // 30 IMFAttributes methods
        void GetItem();
        void GetItemType();
        void CompareItem();
        void Compare();
        int GetUINT32([In] ref Guid guidKey, out uint punValue);
        void GetUINT64();
        void GetDouble();
        void GetGUID();
        void GetStringLength();
        void GetString();
        void GetAllocatedString();
        void GetBlobSize();
        void GetBlob();
        void GetAllocatedBlob();
        void GetUnknown();
        void SetItem();
        void DeleteItem();
        void DeleteAllItems();
        int SetUINT32([In] ref Guid guidKey, uint unValue);
        void SetUINT64();
        void SetDouble();
        int SetGUID([In] ref Guid guidKey, [In] ref Guid guidValue);
        void SetString();
        void SetBlob();
        void SetUnknown();
        void LockStore();
        void UnlockStore();
        void GetCount();
        void GetItemByIndex();
        void CopyAllItems();
    }

    [ComImport, Guid("c40a00f2-b93a-4d80-ae8c-5a1c634f58e4"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMFSample {
        // 30 IMFAttributes methods (exact vtable alignment!)
        void GetItem();
        void GetItemType();
        void CompareItem();
        void Compare();
        void GetUINT32();
        void GetUINT64();
        void GetDouble();
        void GetGUID();
        void GetStringLength();
        void GetString();
        void GetAllocatedString();
        void GetBlobSize();
        void GetBlob();
        void GetAllocatedBlob();
        void GetUnknown();
        void SetItem();
        void DeleteItem();
        void DeleteAllItems();
        void SetUINT32();
        void SetUINT64();
        void SetDouble();
        void SetGUID();
        void SetString();
        void SetBlob();
        void SetUnknown();
        void LockStore();
        void UnlockStore();
        void GetCount();
        void GetItemByIndex();
        void CopyAllItems();
        // IMFSample own methods
        int GetSampleFlags(out uint pdwSampleFlags);
        int SetSampleFlags(uint dwSampleFlags);
        int GetSampleTime(out long phnsSampleTime);
        int SetSampleTime(long hnsSampleTime);
        int GetSampleDuration(out long phnsSampleDuration);
        int SetSampleDuration(long hnsSampleDuration);
        int GetBufferCount(out uint pdwBufferCount);
        int GetBufferByIndex(uint dwIndex, out IMFMediaBuffer ppBuffer);
        int ConvertToContiguousBuffer(out IMFMediaBuffer ppBuffer);
        void AddBuffer();
        void RemoveBufferByIndex();
        void RemoveAllBuffers();
        int GetTotalLength(out uint pcbTotalLength);
        void CopyToBuffer();
    }

    [ComImport, Guid("045fa593-8799-42b8-bc8d-8968c6453507"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMFMediaBuffer {
        int Lock(out IntPtr ppbBuffer, out uint pcbMaxLength, out uint pcbCurrentLength);
        int Unlock();
        int GetCurrentLength(out uint pcbCurrentLength);
        int SetCurrentLength(uint cbCurrentLength);
        int GetMaxLength(out uint pcbMaxLength);
    }

    [ComImport, Guid("70ae66f2-c809-4e4f-8915-bdcb406b7993"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMFSourceReader {
        int GetStreamSelection(uint dwStreamIndex, [MarshalAs(UnmanagedType.Bool)] out bool pfSelected);
        int SetStreamSelection(uint dwStreamIndex, [MarshalAs(UnmanagedType.Bool)] bool fSelected);
        int GetNativeMediaType(uint dwStreamIndex, uint dwMediaTypeIndex, out IMFMediaType ppMediaType);
        int GetCurrentMediaType(uint dwStreamIndex, out IMFMediaType ppMediaType);
        int SetCurrentMediaType(uint dwStreamIndex, IntPtr pdwReserved, IMFMediaType pMediaType);
        int SetCurrentPosition([In] ref Guid guidTimeFormat, [In] ref long varPosition);
        int ReadSample(uint dwStreamIndex, uint dwControlFlags, out uint pdwActualStreamIndex, out uint pdwStreamFlags, out long pllTimestamp, out IMFSample ppSample);
        int Flush(uint dwStreamIndex);
        void GetServiceForStream();
        void GetPresentationAttribute();
    }

    static void CheckHR(int hr, string where) {
        if (hr < 0) throw new InvalidOperationException(where + " failed: 0x" + hr.ToString("X8"));
    }

    public static void DecodeToWav(string inputPath, string outputPath, int sampleRate, int channels, int bitsPerSample) {
        CheckHR(MFStartup(MF_VERSION, 0), "MFStartup");
        try {
            IMFSourceReader reader;
            CheckHR(MFCreateSourceReaderFromURL(inputPath, IntPtr.Zero, out reader), "MFCreateSourceReaderFromURL");
            CheckHR(reader.SetStreamSelection(MF_SOURCE_READER_ALL_STREAMS, false), "DeselectAll");
            CheckHR(reader.SetStreamSelection(MF_SOURCE_READER_FIRST_AUDIO_STREAM, true), "SelectAudio");

            IMFMediaType outType;
            CheckHR(MFCreateMediaType(out outType), "MFCreateMediaType");
            Guid maj = MF_MT_MAJOR_TYPE, aud = MFMediaType_Audio;
            Guid sub = MF_MT_SUBTYPE, pcm = MFAudioFormat_PCM;
            Guid gCh = MF_MT_AUDIO_NUM_CHANNELS, gSr = MF_MT_AUDIO_SAMPLES_PER_SECOND;
            Guid gBits = MF_MT_AUDIO_BITS_PER_SAMPLE, gAlign = MF_MT_AUDIO_BLOCK_ALIGNMENT, gRate = MF_MT_AUDIO_AVG_BYTES_PER_SEC;
            uint blockAlign = (uint)(channels * (bitsPerSample / 8));
            uint avgBytes = (uint)(sampleRate * blockAlign);
            CheckHR(outType.SetGUID(ref maj, ref aud), "SetMajorType");
            CheckHR(outType.SetGUID(ref sub, ref pcm), "SetSubType");
            CheckHR(outType.SetUINT32(ref gCh, (uint)channels), "SetChannels");
            CheckHR(outType.SetUINT32(ref gSr, (uint)sampleRate), "SetSampleRate");
            CheckHR(outType.SetUINT32(ref gBits, (uint)bitsPerSample), "SetBits");
            CheckHR(outType.SetUINT32(ref gAlign, blockAlign), "SetBlockAlign");
            CheckHR(outType.SetUINT32(ref gRate, avgBytes), "SetAvgBytes");
            CheckHR(reader.SetCurrentMediaType(MF_SOURCE_READER_FIRST_AUDIO_STREAM, IntPtr.Zero, outType), "SetCurrentMediaType");

            IMFMediaType actual;
            CheckHR(reader.GetCurrentMediaType(MF_SOURCE_READER_FIRST_AUDIO_STREAM, out actual), "GetCurrentMediaType");
            uint aCh, aSr, aBits;
            CheckHR(actual.GetUINT32(ref gCh, out aCh), "GetActualCh");
            CheckHR(actual.GetUINT32(ref gSr, out aSr), "GetActualSr");
            CheckHR(actual.GetUINT32(ref gBits, out aBits), "GetActualBits");

            using (MemoryStream ms = new MemoryStream()) {
                byte[] scratch = new byte[65536];
                while (true) {
                    uint actualIdx, flags;
                    long ts;
                    IMFSample sample;
                    CheckHR(reader.ReadSample(MF_SOURCE_READER_FIRST_AUDIO_STREAM, 0, out actualIdx, out flags, out ts, out sample), "ReadSample");
                    if ((flags & MF_SOURCE_READERF_ENDOFSTREAM) != 0) {
                        if (sample != null) Marshal.ReleaseComObject(sample);
                        break;
                    }
                    if (sample == null) continue;
                    try {
                        IMFMediaBuffer buf;
                        CheckHR(sample.ConvertToContiguousBuffer(out buf), "ConvertToContiguousBuffer");
                        try {
                            IntPtr ptr;
                            uint maxLen, curLen;
                            CheckHR(buf.Lock(out ptr, out maxLen, out curLen), "BufferLock");
                            try {
                                if (curLen > 0) {
                                    if (scratch.Length < curLen) scratch = new byte[curLen];
                                    Marshal.Copy(ptr, scratch, 0, (int)curLen);
                                    ms.Write(scratch, 0, (int)curLen);
                                }
                            } finally {
                                buf.Unlock();
                            }
                        } finally {
                            Marshal.ReleaseComObject(buf);
                        }
                    } finally {
                        Marshal.ReleaseComObject(sample);
                    }
                }

                byte[] pcmBytes = ms.ToArray();
                string dir = Path.GetDirectoryName(outputPath);
                if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
                using (BinaryWriter bw = new BinaryWriter(File.Open(outputPath, FileMode.Create))) {
                    uint dataLen = (uint)pcmBytes.Length;
                    uint riffSize = 36 + dataLen;
                    uint aBlock = aCh * (aBits / 8);
                    uint aByteRate = aSr * aBlock;
                    bw.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));
                    bw.Write(riffSize);
                    bw.Write(System.Text.Encoding.ASCII.GetBytes("WAVE"));
                    bw.Write(System.Text.Encoding.ASCII.GetBytes("fmt "));
                    bw.Write((uint)16);
                    bw.Write((ushort)1);
                    bw.Write((ushort)aCh);
                    bw.Write(aSr);
                    bw.Write(aByteRate);
                    bw.Write((ushort)aBlock);
                    bw.Write((ushort)aBits);
                    bw.Write(System.Text.Encoding.ASCII.GetBytes("data"));
                    bw.Write(dataLen);
                    bw.Write(pcmBytes);
                }
                double durSec = pcmBytes.Length / (double)(aSr * aCh * (aBits / 8));
                Console.WriteLine(string.Format("DECODED: {0} -> {1} | {2}Hz {3}ch {4}bit | {5} bytes | {6:F3}s",
                    Path.GetFileName(inputPath), Path.GetFileName(outputPath), aSr, aCh, aBits, pcmBytes.Length, durSec));
            }
            Marshal.ReleaseComObject(actual);
            Marshal.ReleaseComObject(outType);
            Marshal.ReleaseComObject(reader);
        } finally {
            MFShutdown();
        }
    }
}
"@

Add-Type -TypeDefinition $code -Language CSharp
[RawMp3Decoder]::DecodeToWav($InputMp3, $OutputWav, $SampleRate, $Channels, $BitsPerSample)
