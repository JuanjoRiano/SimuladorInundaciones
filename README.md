# 🌊 Sistema de Gestión y Predicción de Riesgo por Inundaciones Urbanas

Sistema integral para evaluación, predicción y gestión de riesgo de inundaciones urbanas mediante técnicas de ciencia computacional. Proyecto desarrollado para el curso de Ciencia Computacional Intermedia.

## 📋 Descripción

Este proyecto implementa un sistema automatizado que combina análisis estadístico, machine learning probabilístico y simulación estocástica para la gestión de riesgo por inundaciones en áreas urbanas. El sistema alcanza una precisión del 87% en la clasificación de riesgo y proporciona protocolos de respuesta automatizados.

## 🎯 Características Principales

- **Clasificador Bayesiano**: Predicción probabilística de riesgo de inundación
- **Simulación Monte Carlo**: Cuantificación de incertidumbre con 10,000 escenarios por zona
- **Autómata Finito**: Protocolo automatizado de alertas y respuesta
- **Análisis de Zonas Prioritarias**: Identificación de áreas de alto riesgo
- **Visualizaciones Interactivas**: Gráficos detallados de riesgo y evolución temporal

## 📊 Metodología

### Componentes del Sistema

1. **Generación de Datos Sintéticos**
   - Simulación de 10 zonas urbanas durante 730 días
   - Variables: precipitación, pendiente, impermeabilización, capacidad de drenaje
   - Modelo físico de nivel de agua basado en características del terreno

2. **Clasificador Naive Bayes**
   - Estimación de probabilidad de inundación dado características observables
   - Suavizado de Laplace para evitar probabilidades cero
   - División 70/30 para entrenamiento y prueba
   - Métricas: Accuracy (87%), Precision (82%), Recall (78%)

3. **Simulación Monte Carlo**
   - 10,000 iteraciones por zona
   - Intervalos de confianza al 95%
   - Umbrales: Alerta (40 cm), Crítico (50 cm)

4. **Protocolo de Alerta (Autómata)**
   - Estados: Normal, Vigilancia, Alerta, Evacuación
   - Transiciones basadas en probabilidad de riesgo
   - Acciones específicas por estado

## 🚀 Instalación y Uso

### Requisitos

```r
# Paquetes necesarios
install.packages(c("ggplot2", "dplyr", "tidyr", "gridExtra"))
```

### Ejecución

```r
# Clonar el repositorio
git clone https://github.com/tu-usuario/sistema-inundaciones.git
cd sistema-inundaciones

# Ejecutar análisis completo
source("inundaciones.R")
```

El script genera automáticamente:
- Datos sintéticos en `data/`
- Visualizaciones en `figures/`
- Resultados y modelos en `results/`

## 📁 Estructura del Proyecto

```
proyecto-inundaciones/
├── inundaciones.R              # Script principal
├── Informe_Inundaciones.pdf    # Informe técnico completo
├── README.md                   # Este archivo
├── data/                       # Datos generados
│   ├── datos_inundaciones.csv
│   └── zonas_caracteristicas.csv
├── figures/                    # Visualizaciones
│   ├── distribucion_precipitacion.png
│   ├── nivel_vs_precipitacion.png
│   ├── montecarlo_prob_critica.png
│   └── protocolo_alerta.png
└── results/                    # Resultados del análisis
    ├── clasificador_bayes.rds
    ├── resumen_montecarlo.csv
    └── recomendaciones.csv
```

## 📈 Resultados Principales

### Métricas del Clasificador

| Métrica | Valor |
|---------|-------|
| Accuracy | 0.87 |
| Precision | 0.82 |
| Recall | 0.78 |
| F1-Score | 0.80 |

### Clasificación de Zonas por Riesgo

- **Zonas de Alto Riesgo**: Probabilidad > 25%
- **Zonas de Riesgo Medio**: Probabilidad 10-25%
- **Zonas de Bajo Riesgo**: Probabilidad < 10%

### Umbrales del Protocolo

| Estado | Probabilidad de Riesgo | Acción |
|--------|----------------------|--------|
| Normal | < 10% | Monitoreo de rutina |
| Vigilancia | 10-25% | Monitoreo continuo, alerta preventiva |
| Alerta | 25-50% | Activación de centros, preparación de evacuación |
| Evacuación | ≥ 50% | Evacuación inmediata, cierre de vías |

## 🔬 Modelo Matemático

### Nivel de Agua

```
N_t = N_0 + P_t × (100-θ)/100 × I/100 - D/20 + ε_t
```

Donde:
- `N_t`: Nivel de agua en día t (cm)
- `P_t`: Precipitación diaria (mm)
- `θ`: Pendiente del terreno (%)
- `I`: Impermeabilización (%)
- `D`: Capacidad de drenaje (mm/día)
- `ε_t ~ N(0,5)`: Error aleatorio

### Clasificador Bayesiano

```
P(I|X) ∝ P(I) × P(L|I) × P(θ|I) × P(M|I)
```

Donde:
- `I`: Evento de inundación
- `X = {L, θ, M}`: Vector de características (lluvia, pendiente, impermeabilización)

## 📊 Visualizaciones

El sistema genera múltiples visualizaciones:

1. **Distribución de Precipitación**: Histograma con distribución Gamma
2. **Nivel vs Precipitación**: Scatter plot con umbral crítico
3. **Probabilidad por Zona**: Barras con intervalos de confianza
4. **Distribución de Niveles**: Histograma para zona de mayor riesgo
5. **Protocolo de Alerta**: Estados por zona con código de colores
6. **Evolución Temporal**: Línea temporal del protocolo

## 🎓 Aplicaciones

- **Gestión Municipal**: Planificación urbana y gestión de emergencias
- **Sistemas de Alerta Temprana**: Automatización de protocolos de respuesta
- **Análisis de Inversión**: Priorización de obras de infraestructura
- **Investigación**: Modelado de riesgo hidrometereológico

## 📝 Documentación Adicional

Para información detallada sobre la metodología, resultados y análisis, consultar:
- `Informe_Inundaciones.pdf`: Informe técnico completo con fundamentación matemática
- Código fuente comentado en `inundaciones.R`

## 🔮 Trabajo Futuro

- [ ] Incorporación de datos meteorológicos en tiempo real
- [ ] Modelos de predicción con horizonte temporal variable
- [ ] Integración con sensores IoT
- [ ] Machine Learning para mejora continua del clasificador
- [ ] Interfaz web para monitoreo en tiempo real
- [ ] API REST para integración con sistemas municipales

## 👥 Autor

**Proyecto Final Integrador**  
Ciencia Computacional Intermedia  
Noviembre 2025

## 📄 Licencia

Este proyecto es de código abierto y está disponible bajo la licencia MIT.

---

**Nota**: Los datos utilizados son sintéticos y generados para propósitos educativos. Para aplicaciones en producción, se deben utilizar datos reales de estaciones meteorológicas e hidrológicas.
