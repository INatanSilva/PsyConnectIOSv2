//
//  ContentView.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import SwiftUI

struct ContentView: View {
    let user: UserModel
    
    @State private var selectedTab = 0
    @State private var showProfile = false
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Dashboard View
            NavigationView {
                VStack(spacing: 20) {
                    // Header
                    HStack {
                        if user.userType == .doctor {
                            Text("Doutor, \(user.name)")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(ColorTheme.textPrimary)
                        }
                        Spacer()
                        Button(action: {
                            showProfile = true
                        }) {
                            Image(systemName: "person.circle.fill")
                                .font(.title)
                                .foregroundColor(ColorTheme.primary)
                        }
                        .sheet(isPresented: $showProfile) {
                            DoctorProfileView(user: user)
                        }
                    }
                    .padding()
                    
                    // Quick Stats
                    HStack(spacing: 15) {
                        StatCard(title: "Pacientes", value: "24", icon: "person.2.fill")
                        StatCard(title: "Consultas", value: "8", icon: "calendar")
                    }
                    .padding(.horizontal)
                    
                    // Today's Schedule
                    VStack(alignment: .leading) {
                        Text("Agenda de Hoje")
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundColor(ColorTheme.textPrimary)
                            .padding(.horizontal)
                        
                        ScrollView {
                            VStack(spacing: 10) {
                                ForEach(1...3, id: \.self) { _ in
                                    SimpleAppointmentCard()
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    
                    Spacer()
                }
                .navigationBarHidden(true)
                .background(ColorTheme.background)
            }
            .tabItem {
                Image(systemName: "house.fill")
                Text("Início")
            }
            .tag(0)
            
            // Patients View
            NavigationView {
                Text("Lista de Pacientes")
                    .navigationTitle("Pacientes")
                    .foregroundColor(ColorTheme.textPrimary)
            }
            .tabItem {
                Image(systemName: "person.2.fill")
                Text("Pacientes")
            }
            .tag(1)
            
            // Schedule View
            NavigationView {
                Text("Agenda")
                    .navigationTitle("Agenda")
                    .foregroundColor(ColorTheme.textPrimary)
            }
            .tabItem {
                Image(systemName: "calendar")
                Text("Agenda")
            }
            .tag(2)
            
            // Notes View
            NavigationView {
                Text("Anotações")
                    .navigationTitle("Anotações")
                    .foregroundColor(ColorTheme.textPrimary)
            }
            .tabItem {
                Image(systemName: "note.text")
                Text("Anotações")
            }
            .tag(3)
        }
        .accentColor(ColorTheme.primary)
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    
    var body: some View {
        VStack {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(ColorTheme.primary)
            Text(value)
                .font(.title)
                .fontWeight(.bold)
                .foregroundColor(ColorTheme.textPrimary)
            Text(title)
                .font(.caption)
                .foregroundColor(ColorTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(ColorTheme.cardBackground)
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

struct SimpleAppointmentCard: View {
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("Maria Silva")
                    .font(.headline)
                    .foregroundColor(ColorTheme.textPrimary)
                Text("Consulta Regular")
                    .font(.subheadline)
                    .foregroundColor(ColorTheme.textSecondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing) {
                Text("14:00")
                    .font(.headline)
                    .foregroundColor(ColorTheme.textPrimary)
                Text("45 min")
                    .font(.caption)
                    .foregroundColor(ColorTheme.textSecondary)
            }
        }
        .padding()
        .background(ColorTheme.cardBackground)
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

#Preview {
    ContentView(user: UserModel(id: "123", email: "test@test.com", userType: .doctor, name: "Dr. Preview", createdAt: Date()))
        .environmentObject(AuthViewModel())
}
