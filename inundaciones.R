# Configuración inicial
set.seed(123)
library(ggplot2)
library(dplyr)
library(tidyr)
library(gridExtra)

dir.create("data", showWarnings = FALSE)
dir.create("figures", showWarnings = FALSE)
dir.create("results", showWarnings = FALSE)

# Función para generar datos sintéticos realistas
generar_datos_inundaciones <- function(n_zonas = 10, n_dias = 365) {
  
  # Características de las zonas
  zonas <- data.frame(
    zona_id = 1:n_zonas,
    pendiente = runif(n_zonas, 0.5, 15),  # Pendiente en %
    impermeabilizacion = runif(n_zonas, 20, 90),  # % impermeabilizado
    capacidad_drenaje = runif(n_zonas, 50, 200)  # mm/día
  )
  
  # Generar serie temporal de precipitación
  datos_temporales <- expand.grid(
    dia = 1:n_dias,
    zona_id = 1:n_zonas
  )
  
  # Simular precipitación diaria (distribución Gamma con eventos extremos)
  datos_temporales$precipitacion <- rgamma(nrow(datos_temporales), shape = 2, scale = 8)
  
  # Añadir eventos extremos aleatorios
  eventos_extremos <- sample(1:nrow(datos_temporales), size = nrow(datos_temporales) * 0.05)
  datos_temporales$precipitacion[eventos_extremos] <- 
    datos_temporales$precipitacion[eventos_extremos] + rexp(length(eventos_extremos), rate = 0.02)
  
  # Unir con características de zonas
  datos <- merge(datos_temporales, zonas, by = "zona_id")
  
  # Calcular nivel de agua basado en precipitación y características
  datos$nivel_base <- with(datos, 
    10 + precipitacion * (100 - pendiente)/100 * impermeabilizacion/100 - 
    capacidad_drenaje/20 + rnorm(nrow(datos), 0, 5)
  )
  datos$nivel_base[datos$nivel_base < 0] <- 0
  
  # Definir si hubo inundación (nivel crítico > 50 cm)
  datos$inundacion <- ifelse(datos$nivel_base > 50, 1, 0)
  
  # Calcular lluvia acumulada 24h (para simplificación, usamos la del día)
  datos$lluvia_acum_24h <- datos$precipitacion
  
  return(list(datos = datos, zonas = zonas))
}

# Generar datos
cat("Generando datos sintéticos...\n")
resultado <- generar_datos_inundaciones(n_zonas = 10, n_dias = 730)
datos <- resultado$datos
zonas_info <- resultado$zonas

# Guardar datos
write.csv(datos, "data/datos_inundaciones.csv", row.names = FALSE)
write.csv(zonas_info, "data/zonas_caracteristicas.csv", row.names = FALSE)

cat("Datos generados exitosamente.\n")
cat(sprintf("Total de registros: %d\n", nrow(datos)))
cat(sprintf("Porcentaje de inundaciones: %.2f%%\n", 
            mean(datos$inundacion) * 100))


cat("\n=== ANÁLISIS EXPLORATORIO ===\n")

# Estadísticas descriptivas
stats_precipitacion <- datos %>%
  group_by(zona_id) %>%
  summarise(
    media_precip = mean(precipitacion),
    percentil_90 = quantile(precipitacion, 0.9),
    max_precip = max(precipitacion),
    tasa_inundacion = mean(inundacion)
  )

print(stats_precipitacion)

# Visualización 1: Distribución de precipitación
p1 <- ggplot(datos, aes(x = precipitacion)) +
  geom_histogram(bins = 50, fill = "steelblue", alpha = 0.7) +
  labs(title = "Distribución de Precipitación Diaria",
       x = "Precipitación (mm)", y = "Frecuencia") +
  theme_minimal()

# Visualización 2: Nivel de agua vs precipitación
p2 <- ggplot(datos, aes(x = precipitacion, y = nivel_base, color = factor(inundacion))) +
  geom_point(alpha = 0.3) +
  geom_hline(yintercept = 50, linetype = "dashed", color = "red") +
  scale_color_manual(values = c("0" = "blue", "1" = "red"),
                     labels = c("No inundación", "Inundación")) +
  labs(title = "Nivel de Agua vs Precipitación",
       x = "Precipitación (mm)", y = "Nivel de Agua (cm)",
       color = "Estado") +
  theme_minimal()

# Visualización 3: Tasa de inundación por zona
p3 <- ggplot(stats_precipitacion, aes(x = factor(zona_id), y = tasa_inundacion * 100)) +
  geom_bar(stat = "identity", fill = "coral") +
  labs(title = "Tasa de Inundación por Zona",
       x = "Zona", y = "Porcentaje de Días con Inundación (%)") +
  theme_minimal()

# Guardar visualizaciones
ggsave("figures/distribucion_precipitacion.png", p1, width = 8, height = 6)
ggsave("figures/nivel_vs_precipitacion.png", p2, width = 8, height = 6)
ggsave("figures/tasa_inundacion_zona.png", p3, width = 8, height = 6)


cat("\n=== CLASIFICADOR BAYESIANO ===\n")

# Preparar datos para clasificación
datos_clasificacion <- datos %>%
  mutate(
    lluvia_categoria = cut(lluvia_acum_24h, 
                           breaks = c(-Inf, 20, 50, Inf),
                           labels = c("Baja", "Media", "Alta")),
    pendiente_cat = cut(pendiente,
                        breaks = c(-Inf, 5, 10, Inf),
                        labels = c("Baja", "Media", "Alta")),
    impermeab_cat = cut(impermeabilizacion,
                        breaks = c(-Inf, 40, 70, Inf),
                        labels = c("Baja", "Media", "Alta"))
  )

# Dividir en entrenamiento y prueba (70-30)
set.seed(123)
indices_train <- sample(1:nrow(datos_clasificacion), 
                        size = 0.7 * nrow(datos_clasificacion))
train_data <- datos_clasificacion[indices_train, ]
test_data <- datos_clasificacion[-indices_train, ]

# Calcular probabilidades a priori
prior_inundacion <- mean(train_data$inundacion)
prior_no_inundacion <- 1 - prior_inundacion

cat(sprintf("P(Inundación) = %.4f\n", prior_inundacion))
cat(sprintf("P(No Inundación) = %.4f\n", prior_no_inundacion))

# Calcular probabilidades condicionales
calcular_likelihood <- function(data, variable, valor, clase) {
  subset_clase <- data[data$inundacion == clase, ]
  prob <- mean(subset_clase[[variable]] == valor, na.rm = TRUE)
  # Suavizado de Laplace
  n_categorias <- length(unique(data[[variable]]))
  prob_suavizada <- (sum(subset_clase[[variable]] == valor, na.rm = TRUE) + 1) / 
                    (nrow(subset_clase) + n_categorias)
  return(prob_suavizada)
}

# Función de clasificación Bayesiana
clasificar_bayes <- function(lluvia_cat, pendiente_cat, impermeab_cat, train_data) {
  
  # P(características | Inundación)
  p_lluvia_dado_inund <- calcular_likelihood(train_data, "lluvia_categoria", 
                                              lluvia_cat, 1)
  p_pendiente_dado_inund <- calcular_likelihood(train_data, "pendiente_cat", 
                                                 pendiente_cat, 1)
  p_impermeab_dado_inund <- calcular_likelihood(train_data, "impermeab_cat", 
                                                 impermeab_cat, 1)
  
  # P(características | No Inundación)
  p_lluvia_dado_no_inund <- calcular_likelihood(train_data, "lluvia_categoria", 
                                                  lluvia_cat, 0)
  p_pendiente_dado_no_inund <- calcular_likelihood(train_data, "pendiente_cat", 
                                                     pendiente_cat, 0)
  p_impermeab_dado_no_inund <- calcular_likelihood(train_data, "impermeab_cat", 
                                                     impermeab_cat, 0)
  
  # Calcular posteriores (sin normalizar)
  posterior_inund <- prior_inundacion * p_lluvia_dado_inund * 
                     p_pendiente_dado_inund * p_impermeab_dado_inund
  
  posterior_no_inund <- prior_no_inundacion * p_lluvia_dado_no_inund * 
                        p_pendiente_dado_no_inund * p_impermeab_dado_no_inund
  
  # Normalizar
  total <- posterior_inund + posterior_no_inund
  prob_inundacion <- posterior_inund / total
  
  return(prob_inundacion)
}

# Aplicar clasificador a datos de prueba
test_data$prob_inundacion <- mapply(
  clasificar_bayes,
  test_data$lluvia_categoria,
  test_data$pendiente_cat,
  test_data$impermeab_cat,
  MoreArgs = list(train_data = train_data)
)

# Evaluar desempeño
test_data$prediccion <- ifelse(test_data$prob_inundacion > 0.5, 1, 0)

confusion_matrix <- table(Real = test_data$inundacion, 
                          Predicho = test_data$prediccion)
accuracy <- sum(diag(confusion_matrix)) / sum(confusion_matrix)
precision <- confusion_matrix[2,2] / sum(confusion_matrix[,2])
recall <- confusion_matrix[2,2] / sum(confusion_matrix[2,])
f1_score <- 2 * (precision * recall) / (precision + recall)

cat("\nMatriz de Confusión:\n")
print(confusion_matrix)
cat(sprintf("\nAccuracy: %.4f\n", accuracy))
cat(sprintf("Precision: %.4f\n", precision))
cat(sprintf("Recall: %.4f\n", recall))
cat(sprintf("F1-Score: %.4f\n", f1_score))

# Guardar resultados del clasificador
resultados_clasificador <- list(
  confusion_matrix = confusion_matrix,
  metricas = data.frame(
    accuracy = accuracy,
    precision = precision,
    recall = recall,
    f1_score = f1_score
  )
)
saveRDS(resultados_clasificador, "results/clasificador_bayes.rds")


cat("\n=== SIMULACIÓN MONTE CARLO ===\n")

# Parámetros de simulación
n_simulaciones <- 10000
umbral_critico <- 50  # cm
umbral_alerta <- 40   # cm

# Función de simulación para una zona específica
simular_escenario_zona <- function(zona_id, zonas_info, n_sim = 10000) {
  
  zona <- zonas_info[zonas_info$zona_id == zona_id, ]
  
  # Simular precipitaciones extremas (distribución Gamma con parámetros ajustados)
  precipitaciones <- rgamma(n_sim, shape = 3, scale = 25)
  
  # Calcular nivel de agua para cada escenario
  niveles <- numeric(n_sim)
  for (i in 1:n_sim) {
    nivel <- 10 + precipitaciones[i] * (100 - zona$pendiente)/100 * 
             zona$impermeabilizacion/100 - zona$capacidad_drenaje/20 + 
             rnorm(1, 0, 5)
    niveles[i] <- max(0, nivel)
  }
  
  # Calcular probabilidades
  prob_excede_critico <- mean(niveles > umbral_critico)
  prob_excede_alerta <- mean(niveles > umbral_alerta)
  
  # Error estándar
  se_critico <- sqrt(prob_excede_critico * (1 - prob_excede_critico) / n_sim)
  se_alerta <- sqrt(prob_excede_alerta * (1 - prob_excede_alerta) / n_sim)
  
  return(list(
    zona_id = zona_id,
    niveles = niveles,
    precipitaciones = precipitaciones,
    prob_critico = prob_excede_critico,
    se_critico = se_critico,
    prob_alerta = prob_excede_alerta,
    se_alerta = se_alerta,
    nivel_medio = mean(niveles),
    nivel_percentil_95 = quantile(niveles, 0.95)
  ))
}

# Ejecutar simulaciones para todas las zonas
cat("Ejecutando simulaciones Monte Carlo...\n")
resultados_montecarlo <- lapply(1:nrow(zonas_info), 
                                simular_escenario_zona, 
                                zonas_info = zonas_info,
                                n_sim = n_simulaciones)

# Consolidar resultados
resumen_montecarlo <- do.call(rbind, lapply(resultados_montecarlo, function(x) {
  data.frame(
    zona_id = x$zona_id,
    prob_critico = x$prob_critico,
    se_critico = x$se_critico,
    prob_alerta = x$prob_alerta,
    se_alerta = x$se_alerta,
    nivel_medio = x$nivel_medio,
    nivel_p95 = x$nivel_percentil_95
  )
}))

print(resumen_montecarlo)

# Visualización de resultados Monte Carlo
p4 <- ggplot(resumen_montecarlo, aes(x = factor(zona_id), y = prob_critico * 100)) +
  geom_bar(stat = "identity", fill = "darkred", alpha = 0.7) +
  geom_errorbar(aes(ymin = (prob_critico - 1.96*se_critico) * 100,
                    ymax = (prob_critico + 1.96*se_critico) * 100),
                width = 0.2) +
  labs(title = "Probabilidad de Exceder Umbral Crítico por Zona",
       x = "Zona", y = "Probabilidad (%) con IC 95%") +
  theme_minimal()

ggsave("figures/montecarlo_prob_critica.png", p4, width = 10, height = 6)

# Visualización distribución de niveles para zona de mayor riesgo
zona_mayor_riesgo <- resumen_montecarlo$zona_id[which.max(resumen_montecarlo$prob_critico)]
datos_zona_riesgo <- resultados_montecarlo[[zona_mayor_riesgo]]

p5 <- ggplot(data.frame(nivel = datos_zona_riesgo$niveles), aes(x = nivel)) +
  geom_histogram(bins = 50, fill = "orange", alpha = 0.7) +
  geom_vline(xintercept = umbral_alerta, linetype = "dashed", 
             color = "yellow", size = 1) +
  geom_vline(xintercept = umbral_critico, linetype = "dashed", 
             color = "red", size = 1) +
  annotate("text", x = umbral_alerta, y = 300, label = "Alerta", 
           angle = 90, vjust = -0.5) +
  annotate("text", x = umbral_critico, y = 300, label = "Crítico", 
           angle = 90, vjust = -0.5) +
  labs(title = sprintf("Distribución de Niveles - Zona %d (Mayor Riesgo)", 
                       zona_mayor_riesgo),
       x = "Nivel de Agua (cm)", y = "Frecuencia") +
  theme_minimal()

ggsave("figures/distribucion_zona_riesgo.png", p5, width = 10, height = 6)

# Guardar resultados
saveRDS(resultados_montecarlo, "results/simulacion_montecarlo.rds")
write.csv(resumen_montecarlo, "results/resumen_montecarlo.csv", row.names = FALSE)


cat("\n=== AUTÓMATA FINITO - PROTOCOLO DE ALERTA ===\n")

# Definición del autómata
estados <- c("Normal", "Vigilancia", "Alerta", "Evacuacion")

# Umbrales de decisión (basados en probabilidad de riesgo crítico)
umbral_vigilancia <- 0.10
umbral_alerta <- 0.25
umbral_evacuacion <- 0.50

# Función de transición del autómata
automata_transicion <- function(estado_actual, prob_riesgo) {
  
  if (prob_riesgo < umbral_vigilancia) {
    nuevo_estado <- "Normal"
  } else if (prob_riesgo < umbral_alerta) {
    nuevo_estado <- "Vigilancia"
  } else if (prob_riesgo < umbral_evacuacion) {
    nuevo_estado <- "Alerta"
  } else {
    nuevo_estado <- "Evacuacion"
  }
  
  return(nuevo_estado)
}

# Aplicar autómata a resultados Monte Carlo
resumen_montecarlo$estado_protocolo <- sapply(resumen_montecarlo$prob_critico, 
                                               automata_transicion, 
                                               estado_actual = "Normal")

cat("\nEstados del Protocolo por Zona:\n")
print(resumen_montecarlo[, c("zona_id", "prob_critico", "estado_protocolo")])

# Visualización del protocolo
p6 <- ggplot(resumen_montecarlo, aes(x = factor(zona_id), y = prob_critico * 100, 
                                      fill = estado_protocolo)) +
  geom_bar(stat = "identity") +
  scale_fill_manual(values = c("Normal" = "green", 
                                "Vigilancia" = "yellow",
                                "Alerta" = "orange",
                                "Evacuacion" = "red")) +
  labs(title = "Estado del Protocolo de Alerta por Zona",
       x = "Zona", y = "Probabilidad de Riesgo Crítico (%)",
       fill = "Estado") +
  theme_minimal()

ggsave("figures/protocolo_alerta.png", p6, width = 10, height = 6)

# Simular secuencia temporal del autómata para una zona
simular_protocolo_temporal <- function(zona_id, n_dias = 30) {
  
  # Generar probabilidades de riesgo variables en el tiempo
  probs_riesgo <- pmax(0, pmin(1, rnorm(n_dias, mean = 0.2, sd = 0.15)))
  
  # Inicializar
  estados_temporales <- character(n_dias)
  estados_temporales[1] <- "Normal"
  
  # Simular transiciones
  for (i in 1:n_dias) {
    estado_previo <- ifelse(i == 1, "Normal", estados_temporales[i-1])
    estados_temporales[i] <- automata_transicion(estado_previo, probs_riesgo[i])
  }
  
  return(data.frame(
    dia = 1:n_dias,
    zona_id = zona_id,
    prob_riesgo = probs_riesgo,
    estado = factor(estados_temporales, levels = estados)
  ))
}

# Simular para zona de mayor riesgo
protocolo_temporal <- simular_protocolo_temporal(zona_mayor_riesgo, n_dias = 30)

p7 <- ggplot(protocolo_temporal, aes(x = dia, y = prob_riesgo, color = estado)) +
  geom_line(size = 1) +
  geom_point(size = 2) +
  scale_color_manual(values = c("Normal" = "green", 
                                 "Vigilancia" = "yellow",
                                 "Alerta" = "orange",
                                 "Evacuacion" = "red")) +
  labs(title = sprintf("Evolución Temporal del Protocolo - Zona %d", zona_mayor_riesgo),
       x = "Día", y = "Probabilidad de Riesgo",
       color = "Estado") +
  theme_minimal()

ggsave("figures/protocolo_temporal.png", p7, width = 12, height = 6)


cat("\n=== RECOMENDACIONES OPERATIVAS ===\n")

# Identificar zonas prioritarias
zonas_criticas <- resumen_montecarlo %>%
  filter(prob_critico > umbral_alerta) %>%
  arrange(desc(prob_critico))

cat("\nZonas de Alta Prioridad:\n")
print(zonas_criticas[, c("zona_id", "prob_critico", "estado_protocolo")])

# Generar recomendaciones
recomendaciones <- data.frame(
  zona_id = resumen_montecarlo$zona_id,
  estado = resumen_montecarlo$estado_protocolo,
  prioridad = ifelse(resumen_montecarlo$prob_critico > umbral_evacuacion, "Crítica",
                     ifelse(resumen_montecarlo$prob_critico > umbral_alerta, "Alta",
                            ifelse(resumen_montecarlo$prob_critico > umbral_vigilancia, "Media", "Baja"))),
  accion_recomendada = ifelse(resumen_montecarlo$estado_protocolo == "Evacuacion", 
                               "Evacuación inmediata, cierre de vías",
                        ifelse(resumen_montecarlo$estado_protocolo == "Alerta",
                               "Activar centros de atención, preparar evacuación",
                        ifelse(resumen_montecarlo$estado_protocolo == "Vigilancia",
                               "Monitoreo continuo, alertar a la población",
                               "Monitoreo de rutina")))
)

write.csv(recomendaciones, "results/recomendaciones.csv", row.names = FALSE)


cat("\n=== RESUMEN EJECUTIVO ===\n")
cat(sprintf("Total de zonas analizadas: %d\n", nrow(zonas_info)))
cat(sprintf("Zonas en estado crítico: %d\n", 
            sum(resumen_montecarlo$estado_protocolo == "Evacuacion")))
cat(sprintf("Zonas en alerta: %d\n", 
            sum(resumen_montecarlo$estado_protocolo == "Alerta")))
cat(sprintf("Zona de mayor riesgo: Zona %d (P=%.2f%%)\n", 
            zona_mayor_riesgo, 
            max(resumen_montecarlo$prob_critico) * 100))
cat(sprintf("\nAccuracy del clasificador Bayesiano: %.2f%%\n", accuracy * 100))
cat(sprintf("Número de simulaciones Monte Carlo: %d\n", n_simulaciones))

# Guardar workspace
save.image("results/proyecto_completo.RData")

cat("\n¡Análisis completado exitosamente!\n")
cat("Todos los resultados han sido guardados en las carpetas correspondientes.\n")