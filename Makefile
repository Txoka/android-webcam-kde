QT = Qt6Qml Qt6DBus
build/libwebcam.so: controller.cpp
	mkdir -p build
	/usr/lib/qt6/moc $$(pkg-config --cflags-only-I $(QT)) $< -o build/controller.moc
	$(CXX) -std=c++17 -Wall -Wextra -O2 -fPIC -shared -Ibuild $< -o $@ $$(pkg-config --cflags --libs $(QT))

.PHONY: test
test: build/libwebcam.so
	python3 -m unittest discover -s tests -v
