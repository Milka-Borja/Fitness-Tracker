# Fitness Tracker

## Configuración de Supabase

1. Crea un proyecto Supabase y habilita **Authentication → Providers → Email**.
2. Aplica en orden todos los archivos de `supabase/migrations/` desde el SQL
   Editor o vincula el proyecto con Supabase CLI y ejecuta `supabase db push`.
   Las migraciones crean `activity_records`, sus políticas RLS y la columna
   JSON de puntos GPS de cada ruta.
3. Ejecuta Flutter pasando la URL del proyecto y la clave publishable (o anon):

   ```powershell
   flutter run --dart-define=SUPABASE_URL=https://TU-PROYECTO.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLISHABLE
   ```

   Nunca incluyas una clave `service_role` en la app.
4. Crea una cuenta desde la pantalla de acceso. Si Supabase tiene activada la
   confirmación por correo, confirma la cuenta antes de iniciar sesión. Tras
   establecer o restaurar la sesión de Supabase, pulsa **Iniciar con Huella**;
   la verificación se ejecuta mediante Pigeon antes de permitir el acceso.
5. La pantalla principal tiene controles independientes para pasos/actividad y
   ruta GPS, pero ambos acumulan datos en el mismo entrenamiento. Detén los
   módulos que estén activos y pulsa **Guardar entrenamiento** para crear un
   único registro con pasos, actividad, calorías, duración y los puntos GPS
   recogidos. El mapa de ruta funciona offline y las rutas guardadas muestran
   una miniatura en el historial. En **Historial** puedes listar, crear
   registros manuales, editar y borrar.

La app requiere una sesión de Supabase Auth para acceder al historial. La
biometría verifica al usuario para desbloquear esa sesión, pero no la crea ni
la sustituye.
