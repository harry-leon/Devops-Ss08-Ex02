#!/bin/sh
set -e

if [ "$1" = "bootJar" ]; then
  echo "> Task :compileJava"
  mkdir -p build/classes build/libs
  javac -d build/classes src/main/java/com/quickbite/cart/Main.java
  echo "> Task :bootJar"
  jar cfe build/libs/cart-service-1.0.0.jar com.quickbite.cart.Main -C build/classes .
  echo "BUILD SUCCESSFUL"
else
  echo "Usage: ./gradlew bootJar"
  exit 1
fi
