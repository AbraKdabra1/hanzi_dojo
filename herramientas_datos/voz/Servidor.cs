// Presta una carpeta al navegador de esta misma computadora (solo localhost) y guarda lo que devuelve.
//   servidor.exe <puerto> <carpeta con convertir.html y wav/> <carpeta donde guarda>
//   GET /archivo  ·  POST /nombre.opus  ·  GET /adios para cerrarlo
using System; using System.IO; using System.Net; using System.Text; using System.Text.RegularExpressions;
static class Servidor {
  static void Main(string[] a) {
    var raiz = Path.GetFullPath(a[1]); var sale = Path.GetFullPath(a[2]); Directory.CreateDirectory(sale);
    var h = new HttpListener(); h.Prefixes.Add("http://localhost:" + a[0] + "/"); h.Start(); Console.WriteLine("listo");
    while (true) {
      var c = h.GetContext(); var n = Uri.UnescapeDataString(c.Request.Url.AbsolutePath.TrimStart('/'));
      try {
        if (n == "adios") { c.Response.Close(); h.Stop(); return; }
        if (!Regex.IsMatch(n, @"^[\w\-/]+\.(html|json|wav|opus)$")) { c.Response.StatusCode = 400; c.Response.Close(); continue; }
        if (c.Request.HttpMethod == "POST") {
          if (!Regex.IsMatch(n, @"^[\w\-]+\.(opus|json)$")) { c.Response.StatusCode = 400; c.Response.Close(); continue; }
          using (var f = File.Create(Path.Combine(sale, n))) c.Request.InputStream.CopyTo(f);
          c.Response.Close(); continue;
        }
        if (n == "wavs.json") {
          var l = Encoding.UTF8.GetBytes("[\"" + string.Join("\",\"", Array.ConvertAll(Directory.GetFiles(Path.Combine(raiz, "wav"), "*.wav"), Path.GetFileNameWithoutExtension)) + "\"]");
          c.Response.ContentType = "application/json"; c.Response.OutputStream.Write(l, 0, l.Length); c.Response.Close(); continue;
        }
        var ruta = Path.Combine(raiz, n);
        if (!File.Exists(ruta)) { c.Response.StatusCode = 404; c.Response.Close(); continue; }
        var b = File.ReadAllBytes(ruta); c.Response.ContentType = n.EndsWith(".html") ? "text/html; charset=utf-8" : n.EndsWith(".json") ? "application/json; charset=utf-8" : "application/octet-stream";
        c.Response.Headers["Cache-Control"] = "no-store"; c.Response.ContentLength64 = b.Length; c.Response.OutputStream.Write(b, 0, b.Length); c.Response.Close();
      } catch (Exception e) { Console.WriteLine(n + ": " + e.Message); try { c.Response.Abort(); } catch { } }
    }
  }
}
