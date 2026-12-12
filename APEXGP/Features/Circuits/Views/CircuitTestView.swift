<<<<<<< HEAD
//
//  CircuitTestView.swift
//  f1
//
//  Created by Ameya Palamwar on 02/12/26.
//


import SwiftUI

struct CircuitTestView: View {

    var body: some View {
        VStack(spacing: 20) {

            Text("AUSTIN CIRCUIT")
                .font(.title2.bold())
                .foregroundStyle(.white)

            CircuitSVGView(fileName: "austin-1")
                .frame(height: 280)
                .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.08, green: 0.08, blue: 0.12))
    }
}
#Preview {
    CircuitTestView()
}
=======
//
//  CircuitTestView.swift
//  f1
//
//  Created by Ameya Palamwar on 02/12/26.
//


import SwiftUI

struct CircuitTestView: View {

    var body: some View {
        VStack(spacing: 20) {

            Text("AUSTIN CIRCUIT")
                .font(.title2.bold())
                .foregroundStyle(.white)

            CircuitSVGView(fileName: "austin-1")
                .frame(height: 280)
                .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.08, green: 0.08, blue: 0.12))
    }
}
#Preview {
    CircuitTestView()
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
