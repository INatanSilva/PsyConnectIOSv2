//
//  ContentView.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import SwiftUI

struct ContentView: View {
    @State private var selectedTab = 0
    @State private var showProfile = false
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Dashboard View
            NavigationView {
                VStack(spacing: 20) {
                    // Header
                    HStack {
                        Text("PsyConnect")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.indigo)
                        Spacer()
                        Button(action: {
                            showProfile = true
                        }) {
                            Image(systemName: "person.circle.fill")
                                .font(.title)
                                .foregroundColor(.indigo)
                        }
                        .sheet(isPresented: $showProfile) {
                            DoctorProfileView()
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
            }
            .tabItem {
                Image(systemName: "note.text")
                Text("Anotações")
            }
            .tag(3)
        }
        .accentColor(.indigo)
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
                .foregroundColor(.indigo)
            Text(value)
                .font(.title)
                .fontWeight(.bold)
            Text(title)
                .font(.caption)
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemBackground))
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
                Text("Consulta Regular")
                    .font(.subheadline)
                    .foregroundColor(.gray)
            }
            
            Spacer()
            
            VStack(alignment: .trailing) {
                Text("14:00")
                    .font(.headline)
                Text("45 min")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 2)
    }
}

#Preview {
    ContentView()
}
