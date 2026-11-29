/// Fuera del navegador no hay gtag: todo es un no-op. Ver gtag.dart.
bool gtagCargar(String id) => false;

void gtagApagado(String id, bool apagado) {}

void gtagSet(Map<String, Object?> valores) {}

void gtagSetGeneral(Map<String, Object?> valores) {}

void gtagEvento(String nombre, Map<String, Object?> datos) {}
