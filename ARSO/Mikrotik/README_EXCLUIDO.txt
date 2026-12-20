NOTA SOBRE EL BINARIO EXCLUIDO
==============================

En esta copia de la carpeta ARSO se han incluido todos los ficheros,
excepto:

    chr-7.24.8.img  (128 MB, original en /home/laflame/ARSO/Mikrotik/)

Motivo: GitHub rechaza ficheros individuales de más de 100 MB
(https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-large-files-on-github).
El resto de ficheros de Mikrotik sí se han subido:

    chr-7.24.8-image.tar.gz  (44 MB)
    chr-7.24.8.img.zip       (44 MB)

Cómo recuperar el binario excluido si hiciera falta:
  1) Descargarlo desde la web oficial de MikroTik:
     https://mikrotik.com/download  -> "Cloud Hosted Router" -> versión 7.24.8
     (fichero chr-7.24.8.img, aproximadamente 128 MB).
  2) O descomprimir chr-7.24.8.img.zip, que contiene la misma imagen.

No se ha subido ningún otro fichero >100 MB. Si necesitas mantener
también el .img de 128 MB en el repositorio, dime y lo movemos a
Git LFS u otro almacenamiento, pero con Git LFS gratuito tampoco
cabe sin cambiar de plan.
