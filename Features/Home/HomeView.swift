import SwiftUI

// TODO: Integrate UI/UX Pro Max and Framer Motion animations
struct HomeView: View {
    @State private var animateButton = false
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Ne Yeşim? section
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ne Yeşim?")
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text("Bugün ne pişirelim?")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    
                    // Ne Yeşim? Button
                    NavigationLink(destination: ScanView()) {
                        Text("Ne Yeşim?")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .cornerRadius(10)
                            .scaleEffect(animateButton ? 1.2 : 1.0)
                            .animation(.easeInOut(duration: 0.2), value: animateButton)
                    }
                    .padding(.horizontal)
                    .onTapGesture {
                        animateButton.toggle()
                    }
                    
                    // Dolabında Kullanım Bekleyenler
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Dolabında Kullanım Bekleyenler")
                            .font(.headline)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                // Ödnek öğe kartları
                                VStack {
                                    Image(systemName: "drop.fill")
                                        .font(.system(size: 30))
                                        .foregroundColor(.blue)
                                    Text("Süt")
                                        .font(.caption)
                                }
                                .frame(width: 80, height: 80)
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(8)
                                
                                VStack {
                                    Image(systemName: "leaf.fill")
                                        .font(.system(size: 30))
                                        .foregroundColor(.green)
                                    Text("Domates")
                                        .font(.caption)
                                }
                                .frame(width: 80, height: 80)
                                .background(Color.green.opacity(0.1))
                                .cornerRadius(8)
                            }
                            .padding(.horizontal)
                        }
                    }
                    .padding()
                    
                    // Popüler Tarifler
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Popüler Tarifler")
                            .font(.headline)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading) {
                                    Image(systemName: "photo")
                                        .frame(width: 100, height: 80)
                                        .background(Color.gray.opacity(0.2))
                                        .cornerRadius(8)
                                    Text("Menemen")
                                        .font(.headline)
                                    Text("15 dakika")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .frame(width: 120)
                            }
                            .padding(.horizontal)
                        }
                    }
                    .padding()
                    
                    // Sana Özel
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Sana Özel")
                            .font(.headline)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "leaf.fill")
                                    .foregroundColor(.green)
                                Text("Vejetaryen seçenekler")
                            }
                            HStack {
                                Image(systemName: "clock.fill")
                                    .foregroundColor(.orange)
                                Text("Hızlı yemekler (30 dakikadan az)")
                            }
                            HStack {
                                Image(systemName: "flame.fill")
                                    .foregroundColor(.red)
                                Text("Düşük kalori")
                            }
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(8)
                    }
                    .padding()
                }
                .padding()
            }
            .navigationTitle("Ne Yeşim?")
        }
    }
}
