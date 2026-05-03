//Acá empieza ApiService.kt:
package com.appsolutions.watch

import retrofit2.http.GET
import retrofit2.http.Query

interface ApiService {
    // API de Noticias (Ilimitada y gratis)
    @GET("v1/api.json?rss_url=https%3A%2F%2Fnews.google.com%2Frss%3Fhl%3Des-419%26gl%3DMX%26ceid%3DMX%3Aes-419")
    suspend fun getNews(): NewsResponse

    // API de Películas
    @GET("3/search/movie")
    suspend fun searchMovie(
        @Query("api_key") apiKey: String,
        @Query("query") query: String,
        @Query("language") language: String = "es-MX"
    ): MovieResponse
}

data class NewsResponse(val items: List<Article>)
data class Article(val title: String, val link: String)

data class MovieResponse(val results: List<MovieDetail>)
data class MovieDetail(
    val title: String,
    val overview: String,
    val poster_path: String?,
    val release_date: String?
)

//Acá empieza MainActivity.kt

package com.appsolutions.watch

import android.os.Bundle
import android.util.Log
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import com.appsolutions.watch.databinding.ActivityMainBinding
import com.bumptech.glide.Glide
import kotlinx.coroutines.launch
import retrofit2.Retrofit
import retrofit2.converter.gson.GsonConverterFactory

class MainActivity : AppCompatActivity() {
    private lateinit var binding: ActivityMainBinding
    
    // 1. REEMPLAZA ESTO CON TU LLAVE REAL
    private val TMDB_KEY = "7190628db1ec73e9fe14bbef03ac2ac2"
    
    private var listaNoticias: List<Article> = listOf()
    private var indiceActual = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityMainBinding.inflate(layoutInflater)
        setContentView(binding.root)

        // Iniciamos la carga
        cargarNoticiasYConectar()

        // Configuración del botón Avanzar
        binding.btnAvanzar.setOnClickListener {
            if (indiceActual < listaNoticias.size - 1) {
                indiceActual++
                obtenerPeliculaParaNoticia()
            } else {
                Toast.makeText(this, "Llegaste al final de las noticias", Toast.LENGTH_SHORT).show()
            }
        }

        // Configuración del botón Retroceder
        binding.btnRetroceder.setOnClickListener {
            if (indiceActual > 0) {
                indiceActual--
                obtenerPeliculaParaNoticia()
            }
        }
    }

    private fun cargarNoticiasYConectar() {
        val retrofit = Retrofit.Builder()
            .baseUrl("https://api.rss2json.com/")
            .addConverterFactory(GsonConverterFactory.create())
            .build()
        
        val api = retrofit.create(ApiService::class.java)

        lifecycleScope.launch {
            try {
                val response = api.getNews()
                listaNoticias = response.items.take(20)
                
                if (listaNoticias.isNotEmpty()) {
                    obtenerPeliculaParaNoticia()
                } else {
                    Log.e("WATCH_APP", "La lista de noticias llegó vacía")
                }
            } catch (e: Exception) {
                Log.e("WATCH_APP", "Error noticias: ${e.message}")
                Toast.makeText(this@MainActivity, "Error al obtener noticias", Toast.LENGTH_SHORT).show()
            }
        }
    }

    private fun obtenerPeliculaParaNoticia() {
        val noticia = listaNoticias[indiceActual]
        
        // Limpiamos el título: quitamos caracteres raros y tomamos las primeras 3 palabras
        // Esto hace que la búsqueda en TMDb sea mucho más efectiva
        val busquedaSimplificada = noticia.title
            .replace(Regex("[^A-Za-z0-9 ]"), "")
            .split(" ")
            .filter { it.length > 3 }
            .take(3)
            .joinToString(" ")

        val retrofitMovie = Retrofit.Builder()
            .baseUrl("https://api.themoviedb.org/3/") // IMPORTANTE: Debe terminar en /3/
            .addConverterFactory(GsonConverterFactory.create())
            .build()
        
        val movieApi = retrofitMovie.create(ApiService::class.java)

        lifecycleScope.launch {
            try {
                // Buscamos la película
                val movieRes = movieApi.searchMovie(TMDB_KEY, busquedaSimplificada)
                val peli = movieRes.results.firstOrNull()

                if (peli != null) {
                    mostrarContenido(peli, noticia)
                } else {
                    // Si no encuentra película con 3 palabras, prueba con la primera palabra solamente
                    val busquedaEmergencia = busquedaSimplificada.split(" ").firstOrNull() ?: "Action"
                    val segundaOportunidad = movieApi.searchMovie(TMDB_KEY, busquedaEmergencia)
                    val peliEmergencia = segundaOportunidad.results.firstOrNull()
                    
                    if (peliEmergencia != null) {
                        mostrarContenido(peliEmergencia, noticia)
                    } else {
                        saltarALaSiguiente()
                    }
                }
            } catch (e: Exception) {
                Log.e("WATCH_APP", "Error TMDb: ${e.message}")
                saltarALaSiguiente()
            }
        }
    }

    private fun mostrarContenido(peli: MovieDetail, noticia: Article) {
        // Asignamos textos a la pantalla
        binding.txtTitle.text = peli.title
        binding.txtDesc.text = peli.overview
        
        val recomendacion = when {
            noticia.title.contains("NASA", true) || noticia.title.contains("espacio", true) -> "Ideal para amantes de la ciencia."
            noticia.title.contains("cine", true) || noticia.title.contains("estreno", true) -> "Novedad del séptimo arte."
            else -> "Basado en la actualidad de hoy."
        }
        
        binding.txtReason.text = "$recomendacion\n(Noticia: ${noticia.title})"
        
        // Cargamos la imagen con Glide
        if (!peli.poster_path.isNullOrEmpty()) {
            val urlPoster = "https://image.tmdb.org/t/p/w500${peli.poster_path}"
            Glide.with(this@MainActivity)
                .load(urlPoster)
                .into(binding.imgPoster)
        } else {
            // Imagen por defecto si no hay poster
            binding.imgPoster.setImageResource(android.R.drawable.ic_menu_gallery)
        }
    }

    private fun saltarALaSiguiente() {
        if (indiceActual < listaNoticias.size - 1) {
            indiceActual++
            obtenerPeliculaParaNoticia()
        }
    }
}

//Acá empieza main_activity.xml

<?xml version="1.0" encoding="utf-8"?>
<RelativeLayout xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:app="http://schemas.android.com/apk/res-auto"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="#121212"
    android:padding="16dp">

    <TextView
        android:id="@+id/txtHeader"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:text="RECOMENDACIÓN DEL DÍA"
        android:textColor="#BB86FC"
        android:textStyle="bold"
        android:layout_centerHorizontal="true"
        android:layout_marginBottom="20dp"
        android:textSize="18sp"/>

    <androidx.cardview.widget.CardView
        android:id="@+id/cardMovie"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_below="@id/txtHeader"
        app:cardBackgroundColor="#1E1E1E"
        app:cardCornerRadius="16dp"
        android:layout_marginTop="10dp">

        <LinearLayout
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:orientation="vertical"
            android:padding="16dp">

            <ImageView
                android:id="@+id/imgPoster"
                android:layout_width="match_parent"
                android:layout_height="320dp"
                android:scaleType="centerInside"
                android:layout_marginBottom="12dp"
                android:src="@android:drawable/ic_menu_report_image"/>

            <TextView
                android:id="@+id/txtTitle"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:textColor="#FFFFFF"
                android:textSize="22sp"
                android:textStyle="bold"/>

            <TextView
                android:id="@+id/txtReason"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:textColor="#03DAC5"
                android:layout_marginTop="8dp"
                android:textStyle="italic"/>

            <TextView
                android:id="@+id/txtDesc"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:textColor="#CCCCCC"
                android:layout_marginTop="12dp"
                android:maxLines="5"
                android:ellipsize="end"/>
        </LinearLayout>
    </androidx.cardview.widget.CardView>

    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_alignParentBottom="true"
        android:orientation="horizontal"
        android:weightSum="2">

        <Button
            android:id="@+id/btnRetroceder"
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:text="Atrás"
            android:layout_marginEnd="5dp"
            android:backgroundTint="#3700B3"/>

        <Button
            android:id="@+id/btnAvanzar"
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1"
            android:text="Siguiente"
            android:layout_marginStart="5dp"
            android:backgroundTint="#6200EE"/>
    </LinearLayout>

</RelativeLayout>

//Acá empieza AndroidManifest.xml

<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="com.appsolutions.watch">

    <uses-permission android:name="android.permission.INTERNET" />

    <application
        android:allowBackup="true"
        android:icon="@mipmap/ic_launcher"
        android:label="RecomiendaApp"
        android:theme="@style/Theme.AppCompat.NoActionBar">
        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>

