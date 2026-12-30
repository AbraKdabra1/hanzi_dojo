// Genera frases con Kokoro (biblioteca de sherpa-onnx). Cada renglón de la
// lista: voz <tab> velocidad <tab> archivo.wav <tab> texto (UTF-8).
//   hablar.exe <carpeta de la biblioteca> <carpeta del modelo> <lexicones> <lista.tsv> <carpeta de salida>
// Lo que ya está grabado se lo salta: si se interrumpe, se vuelve a correr y sigue.
// HILOS=2 para correr varios a la vez; siempre cede el paso a los demás programas.
using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

static class Hablar {
  [StructLayout(LayoutKind.Sequential)] struct Vits { public IntPtr a, b, c, d; public float e, f, g; public IntPtr h; }
  [StructLayout(LayoutKind.Sequential)] struct Matcha { public IntPtr a, b, c, d, e; public float f, g; public IntPtr h; }
  [StructLayout(LayoutKind.Sequential)] struct Kokoro { public IntPtr model, voices, tokens, dataDir; public float lengthScale; public IntPtr dictDir, lexicon, lang; }
  [StructLayout(LayoutKind.Sequential)] struct Kitten { public IntPtr a, b, c, d; public float e; }
  [StructLayout(LayoutKind.Sequential)] struct Zip { public IntPtr a, b, c, d, e, f; public float g, h, i, j; }
  [StructLayout(LayoutKind.Sequential)] struct Pocket { public IntPtr a, b, c, d, e, f, g; public int h; }
  [StructLayout(LayoutKind.Sequential)] struct Super { public IntPtr a, b, c, d, e, f, g; }
  [StructLayout(LayoutKind.Sequential)] struct Modelo { public Vits vits; public int hilos, debug; public IntPtr provider; public Matcha matcha; public Kokoro kokoro; public Kitten kitten; public Zip zip; public Pocket pocket; public Super sup; }
  [StructLayout(LayoutKind.Sequential)] struct Config { public Modelo model; public IntPtr ruleFsts; public int maxOraciones; public IntPtr ruleFars; public float silencio; }
  [StructLayout(LayoutKind.Sequential)] struct Sonido { public IntPtr muestras; public int n, tasa; }

  const string Dll = "sherpa-onnx-c-api";
  [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern bool SetDllDirectory(string d);
  [DllImport("kernel32", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibrary(string d);
  [DllImport(Dll, CallingConvention = CallingConvention.Cdecl)] static extern IntPtr SherpaOnnxCreateOfflineTts(ref Config c);
  [DllImport(Dll, CallingConvention = CallingConvention.Cdecl)] static extern int SherpaOnnxOfflineTtsNumSpeakers(IntPtr t);
  [DllImport(Dll, CallingConvention = CallingConvention.Cdecl)] static extern IntPtr SherpaOnnxOfflineTtsGenerate(IntPtr t, IntPtr texto, int sid, float vel);
  [DllImport(Dll, CallingConvention = CallingConvention.Cdecl)] static extern void SherpaOnnxDestroyOfflineTtsGeneratedAudio(IntPtr a);

  static IntPtr U(string s) {
    var b = Encoding.UTF8.GetBytes(s + "\0"); var p = Marshal.AllocHGlobal(b.Length); Marshal.Copy(b, 0, p, b.Length); return p;
  }

  static int Main(string[] a) {
    Process.GetCurrentProcess().PriorityClass = ProcessPriorityClass.BelowNormal;
    SetDllDirectory(a[0]);
    foreach (var d in new[] { "onnxruntime.dll", "sherpa-onnx-c-api.dll" })
      if (LoadLibrary(Path.Combine(a[0], d)) == IntPtr.Zero) { Console.WriteLine("no cargó " + d + " " + Marshal.GetLastWin32Error()); return 1; }
    var m = a[1].Replace('\\', '/');
    var c = new Config();
    c.model.kokoro.model = U(m + "/model.onnx"); c.model.kokoro.voices = U(m + "/voices.bin"); c.model.kokoro.tokens = U(m + "/tokens.txt");
    c.model.kokoro.dataDir = U(m + "/espeak-ng-data"); c.model.kokoro.lengthScale = 1; c.model.kokoro.lexicon = U(a[2]);
    int hilos; c.model.hilos = int.TryParse(Environment.GetEnvironmentVariable("HILOS"), out hilos) ? hilos : 4; c.model.provider = U("cpu"); c.maxOraciones = 1; c.silencio = 0.2f;
    c.ruleFsts = U(""); // el texto ya viene dictado: nada que convertir
    c.model.debug = Environment.GetEnvironmentVariable("DETALLE") == "1" ? 1 : 0;
    var reloj = Stopwatch.StartNew();
    var tts = SherpaOnnxCreateOfflineTts(ref c);
    if (tts == IntPtr.Zero) { Console.WriteLine("no se pudo abrir el modelo"); return 2; }
    Console.WriteLine("voces: " + SherpaOnnxOfflineTtsNumSpeakers(tts) + ", abrir: " + reloj.ElapsedMilliseconds + " ms");
    double total = 0; reloj.Restart(); int hechas = 0;
    foreach (var r in File.ReadAllLines(a[3], Encoding.UTF8)) {
      var x = r.Split('\t'); if (x.Length < 4) continue;
      var ruta = Path.Combine(a[4], x[2]); if (File.Exists(ruta)) continue;
      var t = U(x[3]);
      var p = SherpaOnnxOfflineTtsGenerate(tts, t, int.Parse(x[0]), float.Parse(x[1], CultureInfo.InvariantCulture));
      Marshal.FreeHGlobal(t);
      if (p == IntPtr.Zero) { Console.WriteLine("FALLO " + x[2]); continue; }
      var s = (Sonido)Marshal.PtrToStructure(p, typeof(Sonido));
      var f = new float[s.n]; if (s.n > 0) Marshal.Copy(s.muestras, f, 0, s.n);
      SherpaOnnxDestroyOfflineTtsGeneratedAudio(p);
      if (s.n == 0) { Console.WriteLine("VACIA " + x[2]); continue; }
      Guardar(ruta + ".tmp", f, s.tasa); File.Move(ruta + ".tmp", ruta); total += (double)s.n / s.tasa; hechas++;
    }
    Console.WriteLine(string.Format(CultureInfo.InvariantCulture, "{0} frases, {1:F1} s de voz en {2:F1} s", hechas, total, reloj.Elapsed.TotalSeconds));
    return 0;
  }

  static void Guardar(string ruta, float[] f, int tasa) {
    using (var w = new BinaryWriter(File.Create(ruta))) {
      int n = f.Length * 2;
      w.Write(Encoding.ASCII.GetBytes("RIFF")); w.Write(36 + n); w.Write(Encoding.ASCII.GetBytes("WAVEfmt ")); w.Write(16);
      w.Write((short)1); w.Write((short)1); w.Write(tasa); w.Write(tasa * 2); w.Write((short)2); w.Write((short)16);
      w.Write(Encoding.ASCII.GetBytes("data")); w.Write(n);
      foreach (var v in f) w.Write((short)Math.Max(-32768, Math.Min(32767, Math.Round(v * 32767))));
    }
  }
}
